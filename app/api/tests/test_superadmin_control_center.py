"""Super admin control center: RBAC, admin management, users, support mode, comms, features, settings, commerce."""
import smtplib
import uuid
from datetime import datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

from app.core.security import get_password_hash
from app.main import app
from app.models.platform_admin import PlatformAdminProfile
from app.models.saas import SaasPlan, SaasPlanPrice
from app.models.user import User
from app.services import platform_comms, saas_billing, superadmin_rbac as rbac
from tests.conftest import TestingSessionLocal
from tests.factories import auth, make_gym

client = TestClient(app)
PW = "Sup3r-Secret-Pass!"
API = "/api/v1"


def _db():
    return TestingSessionLocal()


def make_admin(preset=None, permissions=None, root=False, name="Test Admin") -> dict:
    tag = uuid.uuid4().hex[:8]
    db = _db()
    try:
        u = User(email=f"admin-{tag}@example.com", full_name=f"{name} {tag}", hashed_password=get_password_hash(PW), is_superadmin=True,
                 is_active=True, email_verified=True)
        db.add(u)
        db.flush()
        perms = permissions if permissions is not None else (rbac.PRESETS[preset] if preset else [])
        if root:
            # There is one root administrator; an earlier test file may have left its own behind.
            db.query(PlatformAdminProfile).filter(PlatformAdminProfile.is_root.is_(True)).update({"is_root": False})
        if root or preset or permissions is not None:
            db.add(PlatformAdminProfile(user_id=u.id, is_root=root, role_label="root" if root else (preset or "custom"), permissions=perms))
        db.commit()
        return {"id": u.id, "email": u.email}
    finally:
        db.close()


def login(admin, totp=None, expect=200):
    body = {"email": admin["email"], "password": PW}
    if totp:
        body["totp_code"] = totp
    r = client.post(f"{API}/auth/login", json=body)
    assert r.status_code == expect, r.text
    return r


def hdr(admin) -> dict:
    return {"Authorization": f"Bearer {login(admin).json()['access_token']}"}


@pytest.fixture(scope="module")
def root():
    return make_admin(root=True, name="Root")


@pytest.fixture()
def rh(root):
    return hdr(root)


def make_user(h, name="Pat Member", account_type="independent"):
    tag = uuid.uuid4().hex[:8]
    r = client.post(f"{API}/superadmin/accounts", headers=h, json={"full_name": f"{name} {tag}", "email": f"user-{tag}@example.com", "account_type": account_type})
    assert r.status_code == 201, r.text
    return r.json()


# ─── RBAC ─────────────────────────────────────────────────────────────────

def test_root_me_and_permission_catalogue(root, rh):
    me = client.get(f"{API}/superadmin/admins/me", headers=rh).json()
    assert me["is_root"] is True and "admins.manage" in me["permissions"]
    cat = client.get(f"{API}/superadmin/admins/permissions", headers=rh).json()
    assert {p["key"] for p in cat["permissions"]} >= {"users.read", "gyms.delete", "admins.manage"}
    assert "support_agent" in cat["presets"]


def test_limited_admin_is_blocked_on_new_and_legacy_routes(root, rh):
    agent = make_admin(preset="support_agent")
    h = hdr(agent)
    assert client.get(f"{API}/superadmin/accounts", headers=h).status_code == 200
    # New routes: refused without the permission.
    assert client.post(f"{API}/superadmin/comms/campaigns", headers=h, json={}).status_code == 403
    assert client.get(f"{API}/superadmin/audit/events", headers=h).status_code == 403
    assert client.get(f"{API}/superadmin/admins", headers=h).status_code == 403
    assert client.put(f"{API}/superadmin/system/settings", headers=h, json={"values": {"app_name": "X"}}).status_code == 403
    # Pre-RBAC routes are guarded too (this used to be open to any super admin).
    victim = make_user(rh)
    assert client.request("DELETE", f"{API}/superadmin/users/{victim['id']}", headers=h, json={
        "confirmation_name": "x", "admin_password": PW, "reason": "x"}).status_code == 403
    assert client.get(f"{API}/superadmin/payments", headers=h).status_code == 403
    assert client.get(f"{API}/superadmin/support/tickets", headers=h).status_code == 200  # support.read
    assert client.get(f"{API}/shop/admin/offers", headers=h).status_code == 403  # shop.read not granted
    # Denials are audited.
    events = client.get(f"{API}/superadmin/audit/events?action=ACCESS_DENIED", headers=rh).json()
    assert any(e["actor_id"] == agent["id"] for e in events)


def test_legacy_admin_without_profile_keeps_access_but_not_admin_management(root, rh):
    legacy = make_admin()  # no profile: created before RBAC existed
    h = hdr(legacy)
    assert client.get(f"{API}/superadmin/overview", headers=h).status_code == 200
    assert client.get(f"{API}/superadmin/accounts", headers=h).status_code == 200
    assert client.get(f"{API}/superadmin/admins", headers=h).status_code == 403


def test_only_root_manages_admins_and_no_privilege_escalation(root, rh):
    r = client.post(f"{API}/superadmin/admins", headers=rh, json={
        "full_name": "New Finance", "email": f"fin-{uuid.uuid4().hex[:6]}@example.com", "password": PW, "preset": "finance"})
    assert r.status_code == 201, r.text
    created = r.json()
    assert created["is_root"] is False and "billing.write" in created["permissions"] and "users.delete" not in created["permissions"]
    fin = {"id": created["id"], "email": created["email"]}
    fh = hdr(fin)
    # A non-root admin cannot create admins or edit permissions, even with billing rights.
    assert client.post(f"{API}/superadmin/admins", headers=fh, json={"full_name": "Evil", "email": "evil@example.com", "password": PW, "preset": "read_only"}).status_code == 403
    assert client.patch(f"{API}/superadmin/admins/{fin['id']}", headers=fh, json={"preset": "analyst"}).status_code == 403
    # admins.manage can never be delegated; unknown permissions are rejected.
    assert client.patch(f"{API}/superadmin/admins/{fin['id']}", headers=rh, json={"permissions": ["admins.manage"]}).status_code == 403
    assert client.patch(f"{API}/superadmin/admins/{fin['id']}", headers=rh, json={"permissions": ["nope.read"]}).status_code == 422
    # Root cannot be edited, deactivated or removed, and nobody edits themselves.
    assert client.patch(f"{API}/superadmin/admins/{root['id']}", headers=rh, json={"preset": "analyst"}).status_code == 403
    assert client.post(f"{API}/superadmin/admins/{root['id']}/deactivate", headers=rh).status_code == 403
    # Permission change is audited with before and after.
    ok = client.patch(f"{API}/superadmin/admins/{fin['id']}", headers=rh, json={"permissions": ["overview.read", "billing.read"]})
    assert ok.status_code == 200 and ok.json()["permissions"] == ["billing.read", "overview.read"]
    ev = client.get(f"{API}/superadmin/audit/events?action=ADMIN_PERMISSIONS_CHANGED&resource_type=admin", headers=rh).json()
    mine = [e for e in ev if e["resource_id"] == fin["id"]][0]
    assert "billing.write" in mine["before"]["permissions"] and mine["after"]["permissions"] == ["overview.read", "billing.read"]
    assert mine["actor_id"] == root["id"] and mine["ip_address"]


def test_deactivate_revoke_and_remove_admin(root, rh):
    a = make_admin(preset="analyst")
    h = hdr(a)
    assert client.get(f"{API}/superadmin/admins/me", headers=h).status_code == 200
    assert client.post(f"{API}/superadmin/admins/{a['id']}/deactivate", headers=rh).json()["sessions_revoked"] >= 1
    assert client.get(f"{API}/superadmin/admins/me", headers=h).status_code == 401  # token no longer works
    login(a, expect=403)
    client.post(f"{API}/superadmin/admins/{a['id']}/reactivate", headers=rh)
    h2 = hdr(a)
    sessions = client.get(f"{API}/superadmin/admins/sessions", headers=rh).json()
    mine = [s for s in sessions if s["admin_id"] == a["id"]]
    assert mine
    assert client.post(f"{API}/superadmin/admins/sessions/{mine[0]['id']}/revoke", headers=rh).status_code == 200
    assert client.get(f"{API}/superadmin/admins/me", headers=h2).status_code == 401
    # Removal needs the root password and keeps the person as an ordinary user.
    assert client.post(f"{API}/superadmin/admins/{a['id']}/remove", headers=rh, json={"password": "wrong"}).status_code == 401
    assert client.post(f"{API}/superadmin/admins/{a['id']}/remove", headers=rh, json={"password": PW}).status_code == 200
    db = _db()
    try:
        u = db.get(User, a["id"])
        assert u.is_superadmin is False and u.is_active is True
    finally:
        db.close()


def test_two_factor_login_and_failed_login_alerts(root, rh):
    a = make_admin(preset="read_only")
    h = hdr(a)
    setup = client.post(f"{API}/superadmin/admins/me/2fa/setup", headers=h).json()
    secret = setup["secret"]
    assert setup["otpauth_uri"].startswith("otpauth://totp/")
    assert client.post(f"{API}/superadmin/admins/me/2fa/enable", headers=h, json={"code": "000000"}).status_code == 400
    assert client.post(f"{API}/superadmin/admins/me/2fa/enable", headers=h, json={"code": rbac.totp_now(secret)}).status_code == 200
    r = login(a, expect=401)
    assert r.headers.get("x-2fa-required") == "true"
    login(a, totp="123456", expect=401)
    ok = login(a, totp=rbac.totp_now(secret))
    assert ok.json()["access_token"]
    # Secrets never leak through the admin list.
    listed = client.get(f"{API}/superadmin/admins", headers=rh).text
    assert secret not in listed and "totp_secret" not in listed
    # Five wrong passwords raise a high-severity alert for that admin.
    for _ in range(5):
        client.post(f"{API}/auth/login", json={"email": a["email"], "password": "bad-password"})
    alerts = client.get(f"{API}/superadmin/audit/security/alerts", headers=rh).json()["alerts"]
    assert any(x["type"] == "repeated_failed_logins" and x["admin_id"] == a["id"] and x["severity"] == "high" for x in alerts)
    events = client.get(f"{API}/superadmin/audit/events?action=ADMIN_LOGIN&actor_id={a['id']}", headers=rh).json()
    assert events and all(e["ip_address"] for e in events)
    assert client.get(f"{API}/superadmin/audit/events?action=ADMIN_LOGIN_FAILED&actor_id={a['id']}", headers=rh).json()


# ─── Users ────────────────────────────────────────────────────────────────

def test_user_lifecycle_create_edit_suspend_block_verify_delete(root, rh):
    u = make_user(rh)
    assert u["temporary_password"] and u["status"] == "active" and u["mode"] == "individual"
    uid = u["id"]
    # The temporary password works, and is not stored in the profile response.
    assert client.post(f"{API}/auth/login", json={"email": u["email"], "password": u["temporary_password"]}).status_code == 200
    prof = client.get(f"{API}/superadmin/accounts/{uid}", headers=rh)
    assert prof.status_code == 200
    blob = prof.text
    assert "hashed_password" not in blob and u["temporary_password"] not in blob and "refresh_token" not in blob
    for key in ("login_history", "devices", "workouts", "memberships", "payments", "support_requests", "restrictions", "timeline", "fitness_profile"):
        assert key in prof.json()
    # Edit with audit before/after.
    assert client.patch(f"{API}/superadmin/accounts/{uid}", headers=rh, json={"full_name": "Renamed Person"}).json()["full_name"] == "Renamed Person"
    ev = client.get(f"{API}/superadmin/audit/events?action=USER_UPDATED", headers=rh).json()
    e = [x for x in ev if x["resource_id"] == uid][0]
    assert e["after"]["full_name"] == "Renamed Person" and "full_name" in e["before"]
    # Duplicate email refused.
    assert client.post(f"{API}/superadmin/accounts", headers=rh, json={"full_name": "Dup", "email": u["email"]}).status_code == 409
    # Suspend needs a reason, blocks sign-in and kills sessions; reactivate restores.
    tok = client.post(f"{API}/auth/login", json={"email": u["email"], "password": u["temporary_password"]}).json()["access_token"]
    assert client.post(f"{API}/superadmin/accounts/{uid}/status", headers=rh, json={"action": "suspend"}).status_code == 422
    assert client.post(f"{API}/superadmin/accounts/{uid}/status", headers=rh, json={"action": "suspend", "reason": "Chargeback review"}).status_code == 200
    assert client.get(f"{API}/auth/me", headers={"Authorization": f"Bearer {tok}"}).status_code == 401
    assert client.post(f"{API}/auth/login", json={"email": u["email"], "password": u["temporary_password"]}).status_code == 403
    assert client.get(f"{API}/superadmin/accounts?status=suspended&q={u['email']}", headers=rh).json()[0]["status"] == "suspended"
    assert client.post(f"{API}/superadmin/accounts/{uid}/status", headers=rh, json={"action": "reactivate"}).status_code == 200
    assert client.post(f"{API}/superadmin/accounts/{uid}/status", headers=rh, json={"action": "unblock"}).status_code == 409
    assert client.post(f"{API}/superadmin/accounts/{uid}/status", headers=rh, json={"action": "block", "reason": "Abuse"}).status_code == 200
    assert client.get(f"{API}/superadmin/accounts?status=blocked&q={u['email']}", headers=rh).json()
    assert client.post(f"{API}/superadmin/accounts/{uid}/status", headers=rh, json={"action": "unblock"}).status_code == 200
    # Verification toggles.
    assert client.post(f"{API}/superadmin/accounts/{uid}/verify", headers=rh, json={"verified": False}).status_code == 200
    assert client.get(f"{API}/superadmin/accounts/{uid}", headers=rh).json()["email_verified"] is False
    # Delete needs the exact email, the admin's password and a reason; it is a soft delete.
    body = {"confirm_email": u["email"], "password": PW, "reason": "GDPR request"}
    assert client.post(f"{API}/superadmin/accounts/{uid}/delete", headers=rh, json={**body, "confirm_email": "x@y.z"}).status_code == 400
    assert client.post(f"{API}/superadmin/accounts/{uid}/delete", headers=rh, json={**body, "password": "nope"}).status_code == 401
    assert client.post(f"{API}/superadmin/accounts/{uid}/delete", headers=rh, json=body).status_code == 200
    assert client.get(f"{API}/superadmin/accounts?q={u['email']}", headers=rh).json() == []  # hidden from the directory
    assert client.get(f"{API}/superadmin/accounts?status=deleted&q={u['email']}", headers=rh).json()[0]["status"] == "deleted"
    assert client.post(f"{API}/superadmin/accounts/{uid}/restore", headers=rh).status_code == 200
    assert client.post(f"{API}/auth/login", json={"email": u["email"], "password": u["temporary_password"]}).status_code == 200


def test_directory_filters_pagination_and_never_manages_admins(root, rh):
    a, b = make_user(rh), make_user(rh, account_type="unassigned")
    r = client.get(f"{API}/superadmin/accounts?limit=1&offset=0&mode=individual", headers=rh)
    assert r.status_code == 200 and len(r.json()) == 1 and int(r.headers["x-total-count"]) >= 1
    row = client.get(f"{API}/superadmin/accounts?q={a['email']}", headers=rh).json()[0]
    for k in ("full_name", "email", "created_at", "account_type", "mode", "subscription_status", "last_login", "last_active", "total_workouts", "status", "avatar_url", "phone"):
        assert k in row
    assert client.get(f"{API}/superadmin/accounts?q={a['id']}", headers=rh).json()[0]["id"] == a["id"]
    assert client.get(f"{API}/superadmin/accounts?activity=never_active&q={b['email']}", headers=rh).json()
    assert client.get(f"{API}/superadmin/accounts?registered_from=2999-01-01", headers=rh).json() == []
    assert client.get(f"{API}/superadmin/accounts?status=bogus", headers=rh).status_code == 422
    admin = make_admin(preset="analyst")
    assert client.post(f"{API}/superadmin/accounts/{admin['id']}/status", headers=rh, json={"action": "suspend", "reason": "x"}).status_code == 403
    # A read-only role can look but not touch.
    ro = hdr(make_admin(permissions=["overview.read"]))
    assert client.get(f"{API}/superadmin/accounts/{a['id']}", headers=ro).status_code == 403  # overview.read only
    assert client.post(f"{API}/superadmin/accounts/bulk", headers=ro, json={"ids": [a["id"]], "action": "suspend"}).status_code == 403


def test_bulk_actions_export_and_segments(root, rh):
    users = [make_user(rh) for _ in range(3)]
    ids = [u["id"] for u in users]
    r = client.post(f"{API}/superadmin/accounts/bulk", headers=rh, json={"ids": ids + ["missing-id"], "action": "suspend", "reason": "Bulk review"})
    assert r.json()["done"] == 3 and r.json()["failed"][0]["id"] == "missing-id"
    assert client.get(f"{API}/superadmin/accounts?status=suspended&q={users[0]['email']}", headers=rh).json()
    assert client.post(f"{API}/superadmin/accounts/bulk", headers=rh, json={"ids": ids, "action": "reactivate"}).json()["done"] == 3
    csv = client.get(f"{API}/superadmin/accounts/export?ids={','.join(ids)}", headers=rh)
    assert csv.status_code == 200 and csv.text.count("\n") >= 4 and "hashed" not in csv.text.lower()
    x = client.get(f"{API}/superadmin/accounts/export?ids={ids[0]}&format=xlsx", headers=rh)
    assert x.content[:2] == b"PK"
    seg = client.get(f"{API}/superadmin/accounts/segments", headers=rh).json()
    kinds = {s["kind"] for s in seg}
    assert {"inactive_7", "inactive_30", "inactive_90", "never_onboarded", "stopped_workouts", "failed_payments"} <= kinds
    inactive = client.get(f"{API}/superadmin/accounts/segments?kind=inactive_7&limit=500", headers=rh).json()
    assert inactive["total"] >= 0 and "items" in inactive
    # Role changes only for permitted roles in a gym the user belongs to.
    gym = make_gym()
    staff_id = gym.user_ids["STAFF"]
    assert client.post(f"{API}/superadmin/accounts/{staff_id}/role", headers=rh, json={"workspace_id": gym.id, "role": "OWNER"}).status_code == 422
    assert client.post(f"{API}/superadmin/accounts/{staff_id}/role", headers=rh, json={"workspace_id": gym.id, "role": "MANAGER"}).status_code == 200
    assert client.post(f"{API}/superadmin/accounts/{gym.user_ids['OWNER']}/role", headers=rh, json={"workspace_id": gym.id, "role": "ADMIN"}).status_code == 403


def test_support_mode_is_read_only_audited_and_expires(root, rh):
    gym = make_gym()
    target = gym.user_ids["OWNER"]
    no_perm = hdr(make_admin(preset="analyst"))
    assert client.post(f"{API}/superadmin/accounts/{target}/support-mode", headers=no_perm, json={"reason": "Looking at their dashboard"}).status_code == 403
    assert client.post(f"{API}/superadmin/accounts/{target}/support-mode", headers=rh, json={"reason": "short"}).status_code == 422
    r = client.post(f"{API}/superadmin/accounts/{target}/support-mode", headers=rh, json={"reason": "Customer cannot see invoices", "workspace_id": gym.id})
    assert r.status_code == 200, r.text
    body = r.json()
    sh = {"Authorization": f"Bearer {body['access_token']}"}
    assert body["read_only"] is True and body["expires_in"] == 1800 and "password" not in r.text.lower().replace("passwordreset", "")
    assert client.get(f"{API}/auth/me", headers=sh).json()["id"] == target
    # Writes are refused whatever the endpoint.
    w = client.post(f"{API}/notifications/mark-all-read", headers=sh)
    assert w.status_code == 403 and "read-only" in w.json()["detail"].lower()
    assert client.post(f"{API}/members", headers=sh, json={"first_name": "X"}).status_code == 403
    # Super admins cannot be impersonated.
    assert client.post(f"{API}/superadmin/accounts/{root['id']}/support-mode", headers=rh, json={"reason": "Trying the root account"}).status_code == 403
    assert client.post(f"{API}/superadmin/accounts/support-mode/end", headers=sh).status_code == 200
    assert client.get(f"{API}/auth/me", headers=sh).status_code == 401
    acts = [e["action"] for e in client.get(f"{API}/superadmin/audit/events?resource_type=user", headers=rh).json() if e["resource_id"] == target]
    assert "IMPERSONATION_STARTED" in acts and "IMPERSONATION_ENDED" in acts
    assert client.post(f"{API}/superadmin/accounts/support-mode/end", headers=rh).status_code == 400  # not a support token


# ─── Communications ───────────────────────────────────────────────────────

def _rows(h, cid):
    return client.get(f"{API}/superadmin/comms/campaigns/{cid}?limit=200", headers=h).json()


def test_templates_and_in_app_notification_delivery_and_clicks(root, rh):
    t = client.post(f"{API}/superadmin/comms/templates", headers=rh, json={"name": f"Welcome {uuid.uuid4().hex[:5]}", "channel": "email", "subject": "Hi {{first_name}}", "body": "Hello {{first_name}}"})
    assert t.status_code == 201
    tid = t.json()["id"]
    assert client.put(f"{API}/superadmin/comms/templates/{tid}", headers=rh, json={"name": t.json()["name"], "channel": "email", "body": "Updated body"}).json()["body"] == "Updated body"
    assert any(x["id"] == tid for x in client.get(f"{API}/superadmin/comms/templates", headers=rh).json())
    assert client.delete(f"{API}/superadmin/comms/templates/{tid}", headers=rh).status_code == 200
    assert not any(x["id"] == tid for x in client.get(f"{API}/superadmin/comms/templates", headers=rh).json())

    u = make_user(rh)
    login_tok = client.post(f"{API}/auth/login", json={"email": u["email"], "password": u["temporary_password"]}).json()["access_token"]
    uh = {"Authorization": f"Bearer {login_tok}"}
    r = client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json={
        "kind": "notification", "category": "announcement", "title": "New feature", "body": "Hi {{first_name}}, try it", "channels": ["in_app", "push"],
        "audience": {"kind": "selected", "user_ids": [u["id"]]}, "action_url": "/independent", "send": "now"})
    assert r.status_code == 201, r.text
    camp = r.json()
    assert camp["status"] == "completed" and camp["sent_count"] == 1 and camp["skipped_count"] == 1  # push is not configured here
    detail = _rows(rh, camp["id"])
    statuses = {x["channel"]: x["status"] for x in detail["recipients"]}
    assert statuses == {"in_app": "sent", "push": "skipped_not_configured"}
    notes = client.get(f"{API}/notifications", headers=uh).json()
    items = notes["items"] if isinstance(notes, dict) else notes
    mine = [n for n in items if n["title"] == "New feature"]
    assert mine and mine[0]["action_url"] == "/independent" and mine[0]["message"].startswith("Hi ")
    assert client.post(f"{API}/platform-comms/clicks/{mine[0]['id']}", headers=uh).json()["status"] == "recorded"
    client.post(f"{API}/platform-comms/clicks/{mine[0]['id']}", headers=uh)  # counted once
    assert _rows(rh, camp["id"])["click_count"] == 1
    assert client.post(f"{API}/platform-comms/clicks/{mine[0]['id']}", headers=rh).json()["status"] == "ignored"  # someone else's click


def test_email_delivery_statuses_bounces_retry_and_history(root, rh, monkeypatch):
    u1, u2, u3 = make_user(rh), make_user(rh), make_user(rh)
    ids = [u1["id"], u2["id"], u3["id"]]
    audience = {"kind": "selected", "user_ids": ids}
    # SMTP not configured in tests: recorded honestly, never faked as sent.
    r = client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json={"kind": "email", "category": "warning", "title": "Account warning", "body": "Please review", "audience": audience})
    assert r.json()["status"] == "completed" and r.json()["sent_count"] == 0 and r.json()["skipped_count"] == 3
    assert {x["status"] for x in _rows(rh, r.json()["id"])["recipients"]} == {"skipped_not_configured"}

    class FakeServer:
        sent = []

        def send_message(self, msg):
            to = msg["To"]
            if to == u2["email"]:
                raise smtplib.SMTPRecipientsRefused({to: (550, b"no such user")})
            if to == u3["email"] and not FakeServer.recovered:
                raise smtplib.SMTPServerDisconnected("down")
            FakeServer.sent.append((to, msg["Subject"], msg.get_content()))

    FakeServer.recovered = False

    class Ctx:
        def __enter__(self):
            return FakeServer()

        def __exit__(self, *a):
            return False

    monkeypatch.setattr(platform_comms, "smtp_configured", lambda: True)
    monkeypatch.setattr(platform_comms, "_smtp", lambda: Ctx())
    r = client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json={"kind": "email", "category": "renewal_reminder", "title": "Renewal for {{first_name}}", "body": "Renew soon", "audience": audience})
    camp = r.json()
    assert camp["status"] == "completed_with_errors" and camp["sent_count"] == 1 and camp["failed_count"] == 2
    st = {x["email"]: x["status"] for x in _rows(rh, camp["id"])["recipients"]}
    assert st[u1["email"]] == "sent" and st[u2["email"]] == "bounced" and st[u3["email"]] == "failed"
    assert FakeServer.sent[0][1].startswith("Renewal for ") and "Unsubscribe" not in FakeServer.sent[0][2]  # renewal reminders are transactional
    # Retry re-sends failures only (a bounced address stays bounced).
    FakeServer.recovered = True
    assert client.post(f"{API}/superadmin/comms/campaigns/{camp['id']}/retry", headers=rh).json()["sent_count"] == 2
    st = {x["email"]: x["status"] for x in _rows(rh, camp["id"])["recipients"]}
    assert st[u2["email"]] == "bounced" and st[u3["email"]] == "sent"
    hist = client.get(f"{API}/superadmin/comms/history?status=bounced&q={u2['email']}", headers=rh).json()
    assert hist and hist[0]["recipient"] == u2["email"] and hist[0]["subject"].startswith("Renewal") and hist[0]["sender"] and hist[0]["sent_at"] is None
    summ = client.get(f"{API}/superadmin/comms/history/summary", headers=rh).json()
    assert summ["by_channel"]["email"]["bounced"] >= 1


def test_promotional_consent_unsubscribe_and_rate_limit(root, rh, monkeypatch):
    u = make_user(rh)
    uh = {"Authorization": f"Bearer {client.post(f'{API}/auth/login', json={'email': u['email'], 'password': u['temporary_password']}).json()['access_token']}"}
    promo = {"kind": "notification", "category": "promotional", "title": "Big sale", "body": "50% off", "audience": {"kind": "selected", "user_ids": [u["id"]]}}
    c = client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json=promo).json()
    assert c["sent_count"] == 0 and _rows(rh, c["id"])["recipients"][0]["status"] == "skipped_no_consent"
    pv = client.post(f"{API}/superadmin/comms/audience/preview", headers=rh, json={"audience": promo["audience"], "category": "promotional", "kind": "notification"}).json()
    assert pv["matched"] == 1 and pv["will_be_skipped_for_consent"] == 1
    assert client.put(f"{API}/platform-comms/preferences", headers=uh, json={"promotional_opt_in": True}).json()["promotional_opt_in"] is True
    assert client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json=promo).json()["sent_count"] == 1
    # One-click unsubscribe needs the signed token and blocks promotional and announcement messages.
    assert client.post(f"{API}/platform-comms/unsubscribe", json={"user_id": u["id"], "token": "forged"}).status_code == 400
    assert client.post(f"{API}/platform-comms/unsubscribe", json={"user_id": u["id"], "token": platform_comms.unsubscribe_token(u["id"])}).status_code == 200
    assert client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json=promo).json()["sent_count"] == 0
    ann = {**promo, "category": "announcement"}
    assert _rows(rh, client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json=ann).json()["id"])["recipients"][0]["status"] == "skipped_unsubscribed"
    warn = {**promo, "category": "warning", "title": "Security warning"}
    assert client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json=warn).json()["sent_count"] == 1  # warnings still reach them
    # Rate limit per admin per hour.
    monkeypatch.setattr(platform_comms, "MAX_RECIPIENTS_PER_HOUR", 1)
    limited = make_admin(preset="content_manager")
    lh = hdr(limited)
    ok = client.post(f"{API}/superadmin/comms/campaigns", headers=lh, json={**warn, "title": "One"})
    assert ok.status_code == 201
    assert client.post(f"{API}/superadmin/comms/campaigns", headers=lh, json={**warn, "title": "Two"}).status_code == 429


def test_scheduling_cancel_and_background_job(root, rh):
    u = make_user(rh)
    base = {"kind": "notification", "category": "announcement", "title": "Scheduled hello", "body": "later", "audience": {"kind": "selected", "user_ids": [u["id"]]}}
    soon = (datetime.now(timezone.utc) + timedelta(hours=2)).isoformat()
    assert client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json={**base, "send": "schedule", "scheduled_at": (datetime.now(timezone.utc) - timedelta(hours=1)).isoformat()}).status_code == 422
    c = client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json={**base, "send": "schedule", "scheduled_at": soon}).json()
    assert c["status"] == "scheduled" and c["sent_count"] == 0
    cancelled = client.post(f"{API}/superadmin/comms/campaigns/{c['id']}/cancel", headers=rh).json()
    assert cancelled["status"] == "cancelled"
    assert client.post(f"{API}/superadmin/comms/campaigns/{c['id']}/send", headers=rh).status_code == 409
    # A due scheduled campaign is delivered by the job.
    due = client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json={**base, "send": "schedule", "scheduled_at": soon}).json()
    db = _db()
    try:
        from app.models.platform_admin import PlatformCampaign

        row = db.get(PlatformCampaign, due["id"])
        row.scheduled_at = datetime.now(timezone.utc).replace(tzinfo=None) - timedelta(minutes=1)
        db.commit()
        result = platform_comms.run_due_campaigns(db)
        assert due["id"] in result["results"] and result["results"][due["id"]]["sent"] == 1
    finally:
        db.close()
    assert _rows(rh, due["id"])["status"] == "completed"
    bad = client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json={**base, "audience": {"kind": "everyone"}})
    assert bad.status_code == 422
    assert client.post(f"{API}/superadmin/comms/campaigns", headers=rh, json={**base, "action_url": "javascript:alert(1)"}).status_code == 422


# ─── Features, settings, maintenance ──────────────────────────────────────

def test_feature_flags_rollout_overrides_and_rollback(root, rh):
    key = f"new-dashboard-{uuid.uuid4().hex[:5]}"
    f = client.post(f"{API}/superadmin/features", headers=rh, json={"key": key, "name": "New dashboard", "enabled": True, "audience": "all", "rollout_percent": 100})
    assert f.status_code == 201, f.text
    fid = f.json()["id"]
    gym, = [make_gym()]
    owner = {"Authorization": gym.headers["OWNER"]["Authorization"]} if isinstance(gym.headers["OWNER"], dict) else gym.headers["OWNER"]
    assert client.get(f"{API}/features/evaluate", headers=gym.headers["OWNER"]).json()[key] is True
    client.patch(f"{API}/superadmin/features/{fid}", headers=rh, json={"audience": "individuals"})
    assert client.get(f"{API}/features/evaluate", headers=gym.headers["OWNER"]).json()[key] is False  # gym accounts are excluded
    # Per-workspace override wins over audience.
    client.post(f"{API}/superadmin/features/{fid}/overrides", headers=rh, json={"subject_type": "workspace", "subject_id": gym.id, "enabled": True})
    assert client.get(f"{API}/features/evaluate", headers=gym.headers["OWNER"]).json()[key] is True
    assert client.post(f"{API}/superadmin/features/{fid}/overrides", headers=rh, json={"subject_type": "user", "subject_id": "nope", "enabled": True}).status_code == 404
    # Gradual rollout: 0% shows to nobody, 100% to everybody, buckets are stable.
    client.patch(f"{API}/superadmin/features/{fid}", headers=rh, json={"audience": "all", "rollout_percent": 0})
    other = make_gym()
    assert client.get(f"{API}/features/evaluate", headers=other.headers["OWNER"]).json()[key] is False
    seen = {client.get(f"{API}/features/evaluate", headers=other.headers["OWNER"]).json()[key] for _ in range(3)}
    assert len(seen) == 1
    client.patch(f"{API}/superadmin/features/{fid}", headers=rh, json={"rollout_percent": 100})
    assert client.get(f"{API}/features/evaluate", headers=other.headers["OWNER"]).json()[key] is True
    # Rollback restores an older version and keeps history.
    hist = client.get(f"{API}/superadmin/features/{fid}/history", headers=rh).json()
    assert [h["version"] for h in hist][0] == 4
    rolled = client.post(f"{API}/superadmin/features/{fid}/rollback", headers=rh, json={"to_version": 1}).json()
    assert rolled["audience"] == "all" and rolled["rollout_percent"] == 100 and rolled["version"] == 5
    assert client.post(f"{API}/superadmin/features/{fid}/rollback", headers=rh, json={"to_version": 99}).status_code == 404
    assert client.post(f"{API}/superadmin/features", headers=rh, json={"key": key, "name": "Dup"}).status_code == 409
    assert client.get(f"{API}/superadmin/features", headers=hdr(make_admin(preset="analyst"))).status_code == 403


def test_settings_validation_public_endpoint_and_maintenance_mode(root, rh):
    s = client.get(f"{API}/superadmin/system/settings", headers=rh).json()
    keys = {i["key"] for i in s["settings"]}
    assert {"app_name", "maintenance_mode", "terms_url", "logo_url"} <= keys
    text = str(s).lower()
    assert "smtp_password" not in text and "secret_key" not in text
    assert all(set(i) == {"name", "configured", "detail"} for i in s["integrations"])  # booleans only, no values
    assert client.put(f"{API}/superadmin/system/settings", headers=rh, json={"values": {"terms_url": "http://insecure"}}).status_code == 422
    assert client.put(f"{API}/superadmin/system/settings", headers=rh, json={"values": {"brand_color": "purple"}}).status_code == 422
    assert client.put(f"{API}/superadmin/system/settings", headers=rh, json={"values": {"nonsense": "x"}}).status_code == 422
    ok = client.put(f"{API}/superadmin/system/settings", headers=rh, json={"values": {"app_name": "REPSI Test", "terms_url": "https://repsi.app/terms", "system_announcement": "Planned upgrade Friday", "announcement_active": True}})
    assert ok.status_code == 200, ok.text
    pub = client.get(f"{API}/public/platform").json()
    assert pub["app_name"] == "REPSI Test" and pub["announcement"] == "Planned upgrade Friday" and pub["maintenance"] is None
    gym = make_gym()
    assert client.get(f"{API}/auth/me", headers=gym.headers["OWNER"]).status_code == 200
    try:
        assert client.put(f"{API}/superadmin/system/settings", headers=rh, json={"values": {"maintenance_mode": True, "maintenance_message": "Back at 6pm"}}).status_code == 200
        blocked = client.get(f"{API}/auth/me", headers=gym.headers["OWNER"])
        assert blocked.status_code == 200  # /auth/ stays open so people can sign in and see the notice
        other = client.get(f"{API}/members", headers=gym.headers["OWNER"])
        assert other.status_code == 503 and other.json()["detail"]["error_code"] == "MAINTENANCE"
        assert client.get(f"{API}/superadmin/overview", headers=rh).status_code == 200  # admins keep working
        assert client.get(f"{API}/public/platform").json()["maintenance"]["message"] == "Back at 6pm"
        audited = [e["action"] for e in client.get(f"{API}/superadmin/audit/events?resource_type=settings", headers=rh).json()]
        assert "MAINTENANCE_MODE_CHANGED" in audited
    finally:
        client.put(f"{API}/superadmin/system/settings", headers=rh, json={"values": {"maintenance_mode": False, "announcement_active": False}})
    assert client.get(f"{API}/members", headers=gym.headers["OWNER"]).status_code == 200
    assert client.get(f"{API}/superadmin/system/health", headers=rh).json()["database"]["status"] == "HEALTHY"


# ─── Overview, analytics, tasks ───────────────────────────────────────────

def test_overview_analytics_exports_and_tasks_use_real_data(root, rh):
    before = client.get(f"{API}/superadmin/control/overview", headers=rh).json()
    make_user(rh)
    make_user(rh, account_type="unassigned")
    gym = make_gym()
    after = client.get(f"{API}/superadmin/control/overview", headers=rh).json()
    assert after["users"]["total"] >= before["users"]["total"] + 2
    assert after["users"]["new_today"] >= before["users"]["new_today"] + 2
    assert after["users"]["individual"] >= before["users"]["individual"] + 1
    assert after["gyms"]["total"] >= before["gyms"]["total"] + 1 and after["users"]["gym_owners"] >= 1
    for k in ("subscriptions", "revenue", "affiliate", "shop", "support", "charts"):
        assert k in after
    assert after["revenue"]["currency"] == "INR" and len(after["charts"]["registrations"]) == 30
    ranged = client.get(f"{API}/superadmin/control/overview?start=2020-01-01&end=2020-01-07", headers=rh).json()
    assert ranged["users"]["new_in_range"] == 0 and len(ranged["charts"]["registrations"]) == 7
    an = client.get(f"{API}/superadmin/control/analytics?start=2020-01-01&end=2999-01-01", headers=rh)
    assert an.status_code == 200
    a = an.json()
    for k in ("active_users", "registrations", "engagement", "retention", "gym_growth", "subscription_conversion", "revenue_trend", "affiliate", "features", "churn", "inactive"):
        assert k in a
    assert {"dau", "wau", "mau"} <= set(a["active_users"])
    csv = client.get(f"{API}/superadmin/control/analytics/export?format=csv&table=Registrations", headers=rh)
    assert csv.status_code == 200 and csv.text.startswith("Registrations") and "Date,New users" in csv.text
    xl = client.get(f"{API}/superadmin/control/analytics/export?format=xlsx", headers=rh)
    assert xl.content[:2] == b"PK"
    assert client.get(f"{API}/superadmin/control/analytics/export?table=Nope", headers=rh).status_code == 404
    assert client.get(f"{API}/superadmin/control/analytics/export", headers=hdr(make_admin(permissions=["analytics.read"]))).status_code == 403
    tasks = client.get(f"{API}/superadmin/control/tasks", headers=rh).json()
    assert {"gym_approvals", "tickets", "failed_payments", "expirations", "product_approvals"} <= {t["key"] for t in tasks["tasks"]}
    only_billing = client.get(f"{API}/superadmin/control/tasks", headers=hdr(make_admin(permissions=["overview.read", "billing.read"]))).json()
    assert {t["key"] for t in only_billing["tasks"]} == {"failed_payments", "expirations", "trial_endings"}


# ─── Gyms, commerce, shop ─────────────────────────────────────────────────

def test_gym_detail_edit_and_approval_workflow(root, rh):
    gym = make_gym()
    d = client.get(f"{API}/superadmin/gym-ops/{gym.id}", headers=rh).json()
    assert d["id"] == gym.id and d["approval"]["status"] == "approved" and {"members_total", "revenue_total", "member_growth", "checkins_30d"} <= set(d["analytics"])
    assert {t["role"] for t in d["team"]} >= {"OWNER", "TRAINER"}
    assert client.get(f"{API}/superadmin/gym-ops/{gym.id}/people?kind=trainers", headers=rh).status_code == 200
    assert client.get(f"{API}/superadmin/gym-ops/{gym.id}/people?kind=members&q=zzz", headers=rh).json() == []
    assert client.patch(f"{API}/superadmin/gym-ops/{gym.id}", headers=rh, json={"city": "Pune"}).status_code == 200
    ev = [e for e in client.get(f"{API}/superadmin/audit/events?action=GYM_UPDATED", headers=rh).json() if e["resource_id"] == gym.id][0]
    assert ev["after"] == {"city": "Pune"}
    assert client.post(f"{API}/superadmin/gym-ops/{gym.id}/approval", headers=rh, json={"decision": "reject"}).status_code == 422
    assert client.post(f"{API}/superadmin/gym-ops/{gym.id}/approval", headers=rh, json={"decision": "pending", "reason": "Verify documents"}).status_code == 200
    assert gym.id in [g["id"] for g in client.get(f"{API}/superadmin/gym-ops/approvals", headers=rh).json()]
    assert any(t["key"] == "gym_approvals" and t["count"] >= 1 for t in client.get(f"{API}/superadmin/control/tasks", headers=rh).json()["tasks"])
    assert client.post(f"{API}/superadmin/gym-ops/{gym.id}/approval", headers=rh, json={"decision": "reject", "reason": "Fake gym"}).json()["is_active"] is False
    assert client.get(f"{API}/members", headers=gym.headers["OWNER"]).status_code == 403  # a rejected gym is locked out
    assert client.post(f"{API}/superadmin/gym-ops/{gym.id}/approval", headers=rh, json={"decision": "approve"}).json()["is_active"] is True
    assert client.get(f"{API}/members", headers=gym.headers["OWNER"]).status_code == 200
    assert client.patch(f"{API}/superadmin/gym-ops/{gym.id}", headers=hdr(make_admin(preset="analyst")), json={"city": "X"}).status_code == 403


def test_subscriptions_payments_extension_and_coupons(root, rh):
    gym = make_gym()
    client.get(f"{API}/superadmin/subscriptions/gyms?query={gym.slug}", headers=rh)  # creates the trial subscription row
    r = client.get(f"{API}/superadmin/commerce/subscriptions?q={gym.slug}", headers=rh)
    assert r.status_code == 200 and r.json()[0]["status"] == "trialing" and "x-group-counts" in r.headers
    assert client.get(f"{API}/superadmin/commerce/subscriptions?group=trial&limit=1", headers=rh).status_code == 200
    ext = client.post(f"{API}/superadmin/commerce/subscriptions/{gym.id}/extend", headers=rh, json={"days": 30, "reason": "Goodwill after outage"})
    assert ext.status_code == 200 and ext.json()["status"] == "active"
    again = client.post(f"{API}/superadmin/commerce/subscriptions/{gym.id}/extend", headers=rh, json={"days": 30, "reason": "Second month free"}).json()
    assert datetime.fromisoformat(again["period_end"]) - datetime.fromisoformat(ext.json()["period_end"]) == timedelta(days=30)
    assert client.get(f"{API}/superadmin/commerce/subscriptions?group=active&q={gym.slug}", headers=rh).json()
    assert client.post(f"{API}/superadmin/commerce/subscriptions/{gym.id}/extend", headers=rh, json={"days": 30, "reason": "x"}).status_code == 422
    ev = [e for e in client.get(f"{API}/superadmin/audit/events?action=SUBSCRIPTION_MANUAL_EXTENSION", headers=rh).json() if e["resource_id"] == gym.id]
    assert len(ev) == 2 and ev[0]["note"] and ev[0]["before"]["status"]
    assert client.get(f"{API}/superadmin/commerce/payments?status=failed", headers=rh).status_code == 200
    assert client.get(f"{API}/superadmin/commerce/payments/summary", headers=rh).json()["currency"] == "INR"
    assert client.get(f"{API}/superadmin/commerce/refunds", headers=rh).status_code == 200
    assert client.get(f"{API}/superadmin/commerce/individual-subscriptions", headers=rh).json()["available"] is False
    # Coupons
    code = f"SAVE{uuid.uuid4().hex[:5]}".upper()
    c = client.post(f"{API}/superadmin/commerce/coupons", headers=rh, json={"code": code.lower(), "percent_off": 20, "max_redemptions": 5})
    assert c.status_code == 201 and c.json()["code"] == code
    assert client.post(f"{API}/superadmin/commerce/coupons", headers=rh, json={"code": code, "percent_off": 10}).status_code == 409
    assert client.post(f"{API}/superadmin/commerce/coupons", headers=rh, json={"code": "BOTH10", "percent_off": 10, "amount_off_inr": 5}).status_code == 422
    # Checked against the price list checkout uses, so the two can never disagree.
    with TestingSessionLocal() as db:
        saas_billing.sync_catalog(db)
        db.commit()
        price = db.query(SaasPlanPrice).filter_by(billing_cycle="monthly", currency="INR").join(SaasPlan).filter(SaasPlan.is_active.is_(True), SaasPlanPrice.amount_minor > 0).first()
        plan_code, monthly = db.get(SaasPlan, price.plan_id).code, price.amount_minor / 100
    v = client.post(f"{API}/superadmin/commerce/coupons/validate", headers=rh, json={"code": code, "plan_code": plan_code}).json()
    assert v["valid"] and v["price"] == monthly and round(v["discount"], 2) == round(monthly * 0.2, 2)
    client.patch(f"{API}/superadmin/commerce/coupons/{c.json()['id']}", headers=rh, json={"is_active": False})
    assert client.post(f"{API}/superadmin/commerce/coupons/validate", headers=rh, json={"code": code, "plan_code": plan_code}).json()["reasons"] == ["This coupon code isn't valid."]
    assert client.patch(f"{API}/superadmin/commerce/coupons/{c.json()['id']}", headers=rh, json={"percent_off": 99}).status_code == 422
    fin = hdr(make_admin(preset="finance"))
    assert client.get(f"{API}/superadmin/commerce/coupons", headers=fin).status_code == 200
    assert client.get(f"{API}/superadmin/commerce/coupons", headers=hdr(make_admin(preset="content_manager"))).status_code == 403


def test_shop_approval_categories_partners_and_performance(root, rh):
    gym = make_gym()
    offer = {"partner_name": "Nutrabay", "title": f"Whey {uuid.uuid4().hex[:5]}", "category": "protein", "merchant": "nutrabay", "destination_url": "https://example.com/whey"}
    content = hdr(make_admin(permissions=["overview.read", "shop.read", "shop.write"]))  # may add products but not approve them
    created = client.post(f"{API}/shop/admin/offers", headers=content, json=offer)
    assert created.status_code == 201 and created.json()["approval_status"] == "pending"
    oid = created.json()["id"]
    titles = [o["title"] for o in client.get(f"{API}/shop/offers", headers=gym.headers["OWNER"]).json()]
    assert offer["title"] not in titles  # pending products are invisible to users
    assert client.post(f"{API}/superadmin/commerce/shop/offers/{oid}/review", headers=content, json={"decision": "approve"}).status_code == 403
    assert oid in [p["id"] for p in client.get(f"{API}/superadmin/commerce/shop/pending", headers=rh).json()]
    assert any(t["key"] == "product_approvals" and t["count"] >= 1 for t in client.get(f"{API}/superadmin/control/tasks", headers=rh).json()["tasks"])
    assert client.post(f"{API}/superadmin/commerce/shop/offers/{oid}/review", headers=rh, json={"decision": "reject"}).status_code == 422
    assert client.post(f"{API}/superadmin/commerce/shop/offers/{oid}/review", headers=rh, json={"decision": "approve"}).status_code == 200
    assert offer["title"] in [o["title"] for o in client.get(f"{API}/shop/offers", headers=gym.headers["OWNER"]).json()]
    assert client.post(f"{API}/superadmin/commerce/shop/offers/{oid}/review", headers=rh, json={"decision": "approve"}).status_code == 409
    # An admin without approval rights editing a live product sends it back for review.
    upd = client.put(f"{API}/shop/admin/offers/{oid}", headers=content, json={**offer, "destination_url": "https://example.com/new"})
    assert upd.json()["approval_status"] == "pending"
    assert offer["title"] not in [o["title"] for o in client.get(f"{API}/shop/offers", headers=gym.headers["OWNER"]).json()]
    client.post(f"{API}/superadmin/commerce/shop/offers/{oid}/review", headers=rh, json={"decision": "approve"})
    # Root-created products are live at once; merchandising controls visibility/featured/rank.
    live = client.post(f"{API}/shop/admin/offers", headers=rh, json={**offer, "title": offer["title"] + " live"}).json()
    assert live["approval_status"] == "approved"
    m = client.patch(f"{API}/superadmin/commerce/shop/offers/{live['id']}/merchandising", headers=rh, json={"is_featured": True, "rank": 1, "goal_tags": "muscle_gain"})
    assert m.json()["is_featured"] is True
    client.patch(f"{API}/superadmin/commerce/shop/offers/{live['id']}/merchandising", headers=rh, json={"is_active": False})
    assert live["title"] not in [o["title"] for o in client.get(f"{API}/shop/offers", headers=gym.headers["OWNER"]).json()]
    # Categories.
    assert client.post(f"{API}/shop/admin/offers", headers=rh, json={**offer, "category": "yoga_mats"}).status_code == 422
    assert client.post(f"{API}/superadmin/commerce/shop/categories", headers=rh, json={"name": "yoga_mats"}).status_code == 201
    assert client.post(f"{API}/superadmin/commerce/shop/categories", headers=rh, json={"name": "protein"}).status_code == 409
    assert client.post(f"{API}/shop/admin/offers", headers=rh, json={**offer, "title": "Mat", "category": "yoga_mats"}).status_code == 201
    cats = {c["name"]: c for c in client.get(f"{API}/superadmin/commerce/shop/categories", headers=rh).json()}
    assert cats["yoga_mats"]["products"] == 1 and cats["protein"]["builtin"] is True
    assert client.delete(f"{API}/superadmin/commerce/shop/categories/yoga_mats", headers=rh).status_code == 409
    # Partners and performance (clicks are real rows; conversions come from admin-entered partner data).
    p = client.post(f"{API}/superadmin/commerce/affiliates/partners", headers=rh, json={"name": f"Nutrabay {uuid.uuid4().hex[:4]}", "merchant": "nutrabay", "commission_rate_pct": 8, "website_url": "https://nutrabay.com"})
    assert p.status_code == 201
    assert client.post(f"{API}/superadmin/commerce/affiliates/partners", headers=rh, json={"name": p.json()["name"]}).status_code == 409
    assert client.post(f"{API}/superadmin/commerce/affiliates/partners", headers=rh, json={"name": "Bad", "website_url": "http://x"}).status_code == 422
    for _ in range(3):
        client.post(f"{API}/shop/offers/{oid}/click", headers=gym.headers["OWNER"], json={"platform": "web", "source": "shop_home"})
    perf = client.get(f"{API}/superadmin/commerce/affiliates/performance", headers=rh).json()
    row = next(x for x in perf["products"] if x["id"] == oid)
    assert row["clicks"] == 3 and perf["clicks"] >= 3 and any(m["merchant"] == "nutrabay" for m in perf["by_merchant"])
    assert client.get(f"{API}/superadmin/commerce/affiliates/performance", headers=hdr(make_admin(preset="finance"))).status_code == 403


def test_audit_log_filters_and_export(root, rh):
    u = make_user(rh)
    client.post(f"{API}/superadmin/accounts/{u['id']}/status", headers=rh, json={"action": "suspend", "reason": "Test"})
    ev = client.get(f"{API}/superadmin/audit/events?q=suspend&resource_type=user&actor_id={root['id']}&limit=5", headers=rh)
    assert ev.status_code == 200 and int(ev.headers["x-total-count"]) >= 1
    e = ev.json()[0]
    for k in ("actor_id", "actor_name", "action", "resource_type", "resource_id", "created_at", "ip_address", "before", "after", "outcome"):
        assert k in e
    assert e["actor_name"]
    assert client.get(f"{API}/superadmin/audit/events?start=2999-01-01", headers=rh).json() == []
    assert "USER_SUSPEND" in client.get(f"{API}/superadmin/audit/actions", headers=rh).json()
    csv = client.get(f"{API}/superadmin/audit/events/export?q=suspend", headers=rh)
    assert csv.status_code == 200 and csv.text.startswith("Time (UTC),Admin") and "USER_SUSPEND" in csv.text
    act = client.get(f"{API}/superadmin/admins/{root['id']}/activity", headers=rh)
    assert act.status_code == 200 and act.json()
