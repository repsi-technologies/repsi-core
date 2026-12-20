"""Instagram and Facebook ad leads: connect, webhook, file import, tenant and role limits. Meta is always mocked."""
import hashlib
import hmac
import json
import re
from datetime import datetime, timedelta, timezone
from urllib.parse import parse_qs, urlparse

import httpx
import pytest
from fastapi.testclient import TestClient

from app.api.v1 import meta_leads as api
from app.core.config import settings
from app.main import app
from app.models.crm import Lead, LeadActivity, LeadStatus
from app.models.meta_leads import MetaConnectSession, MetaLeadPage, MetaLeadRecord
from app.services import meta_leads as svc
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym

client = TestClient(app)
APP_SECRET = "meta-test-secret"
CRM = "/api/v1/crm/instagram"
META = "/api/v1/integrations/meta"


class FakeMeta:
    """Answers like graph.facebook.com for one Page with one form."""

    def __init__(self):
        self.leads = {"111": self.lead("111", "Asha Rao", "+919812345670")}
        self.calls: list[tuple[str, str]] = []
        self.error: dict | None = None
        self.refuse_ad_fields = False

    @staticmethod
    def lead(id_, name, phone, **extra):
        return {"id": id_, "created_time": "2026-12-01T10:00:00+0000", "form_id": "900", "platform": "ig", "ad_name": "New year offer",
                "field_data": [{"name": "full_name", "values": [name]}, {"name": "phone_number", "values": [phone]},
                               {"name": "what_is_your_goal?", "values": ["Lose weight"]}], **extra}

    def __call__(self, request: httpx.Request) -> httpx.Response:
        path = request.url.path.split("/", 2)[2]
        self.calls.append((request.method, path))
        if path == "oauth/access_token":
            return httpx.Response(200, json={"access_token": "user-token"})
        if path == "me/accounts":
            return httpx.Response(200, json={"data": [
                {"id": "500", "name": "Iron <b>Gym</b>", "access_token": "page-token", "instagram_business_account": {"username": "irongym"}}]})
        if self.error:
            return httpx.Response(400, json={"error": self.error})
        if path == "500/subscribed_apps":
            return httpx.Response(200, json={"success": True})
        if path == "500/leadgen_forms":
            return httpx.Response(200, json={"data": [{"id": "900"}]})
        if self.refuse_ad_fields and "ad_name" in request.url.params.get("fields", ""):
            return httpx.Response(400, json={"error": {"code": 100, "message": "no such field"}})
        if path == "900/leads":
            return httpx.Response(200, json={"data": list(self.leads.values())})
        return httpx.Response(200, json=self.leads[path])


@pytest.fixture
def meta(monkeypatch):
    fake = FakeMeta()
    monkeypatch.setattr(settings, "META_APP_ID", "123")
    monkeypatch.setattr(settings, "META_APP_SECRET", APP_SECRET)
    monkeypatch.setattr(settings, "META_WEBHOOK_VERIFY_TOKEN", "verify-me")
    monkeypatch.setattr(api, "SessionLocal", TestingSessionLocal)
    svc.set_client_for_tests(httpx.Client(transport=httpx.MockTransport(fake)))
    yield fake
    svc.set_client_for_tests(None)
    with TestingSessionLocal() as db:  # every test connects the same Page
        db.query(MetaLeadPage).delete()
        db.query(MetaLeadRecord).delete()
        db.commit()


@pytest.fixture
def gym():
    return make_gym("Lead Gym")


def _choose_page(gym, role="OWNER"):
    url = client.post(f"{CRM}/connect", headers=gym.headers[role]).json()["url"]
    state = parse_qs(urlparse(url).query)["state"][0]
    page = client.get(f"{META}/callback", params={"state": state, "code": "abc"})
    token = re.search(r'name="token" value="([^"]+)"', page.text)
    return state, page, token and token.group(1)


def _connect(gym):
    _, _, token = _choose_page(gym)
    done = client.post(f"{META}/confirm", data={"token": token, "page_id": ["500"]})
    assert done.status_code == 200 and "Instagram is connected" in done.text
    return client.get(CRM, headers=gym.headers["OWNER"]).json()["pages"][0]


def _webhook(lead_id="222", secret=APP_SECRET, page_id="500"):
    raw = json.dumps({"object": "page", "entry": [{"id": page_id, "changes": [
        {"field": "leadgen", "value": {"leadgen_id": lead_id, "page_id": page_id, "form_id": "900"}}]}]}).encode()
    sig = "sha256=" + hmac.new(secret.encode(), raw, hashlib.sha256).hexdigest()
    return client.post(f"{META}/webhook", content=raw, headers={"X-Hub-Signature-256": sig})


def _leads(gym):
    with TestingSessionLocal() as db:
        return db.query(Lead).filter_by(workspace_id=gym.id).all()


def _drain():
    with TestingSessionLocal() as db:
        return svc.drain(db)


def test_not_configured_is_said_plainly(gym):
    assert client.get(CRM, headers=gym.headers["OWNER"]).json() == {"can_connect": False, "can_manage": True, "pages": []}
    assert client.post(f"{CRM}/connect", headers=gym.headers["OWNER"]).status_code == 503
    assert client.post(f"{META}/webhook", content=b"{}").status_code == 401
    assert client.get(f"{META}/webhook", params={"hub.mode": "subscribe", "hub.verify_token": "", "hub.challenge": "1"}).status_code == 403


def test_connect_adds_recent_leads_and_hides_the_token(meta, gym):
    state, page, _ = _choose_page(gym)
    assert "Lead Gym" in page.text and "<b>Gym" not in page.text  # names the gym, escapes Meta's text
    assert "frame-ancestors 'none'" in page.headers["content-security-policy"]
    assert client.get(f"{META}/callback", params={"state": state, "code": "abc"}).status_code == 400  # one use

    row = _connect(gym)
    assert row["instagram_username"] == "irongym" and "token" not in json.dumps(row)
    [lead] = _leads(gym)
    assert (lead.first_name, lead.last_name, lead.phone, lead.source) == ("Asha", "Rao", "+919812345670", "Instagram")
    assert "New year offer" in lead.notes and "Lose weight" in lead.notes
    with TestingSessionLocal() as db:
        assert "page-token" not in db.query(MetaLeadPage).filter_by(workspace_id=gym.id).one().access_token_encrypted
    assert client.post(f"{CRM}/sync", headers=gym.headers["OWNER"]).json() == {"added": 0, "failed": []}


def test_confirm_link_works_once_and_expires(meta, gym):
    _, _, token = _choose_page(gym)
    assert client.post(f"{META}/confirm", data={"token": token}).status_code == 400  # nothing ticked
    with TestingSessionLocal() as db:
        db.query(MetaConnectSession).update({"expires_at": datetime.now(timezone.utc) - timedelta(minutes=1)})
        db.commit()
    assert client.post(f"{META}/confirm", data={"token": token, "page_id": "500"}).status_code == 400
    _, _, token = _choose_page(gym)
    assert client.post(f"{META}/confirm", data={"token": token, "page_id": "500"}).status_code == 200
    assert client.post(f"{META}/confirm", data={"token": token, "page_id": "500"}).status_code == 400


def test_webhook_adds_a_lead_once(meta, gym):
    _connect(gym)
    meta.leads["222"] = meta.lead("222", "Ravi Kumar", "+919812345671", platform="fb")
    assert _webhook(secret="wrong").status_code == 401
    assert _webhook().json() == {"queued": 1}
    assert _webhook().json() == {"queued": 0}
    assert _webhook("333", page_id="999").json() == {"queued": 0}  # a Page nobody connected
    assert _drain()["added"] == 1
    ravi = [x for x in _leads(gym) if x.first_name == "Ravi"]
    assert len(ravi) == 1 and ravi[0].source == "Facebook"


def test_failed_fetch_is_retried_and_asks_to_reconnect(meta, gym):
    _connect(gym)
    meta.leads["222"] = meta.lead("222", "Ravi", "+919812345671")
    _webhook()
    meta.error = {"code": 190, "message": "expired"}
    assert _drain()["retry"] == 1
    assert client.get(CRM, headers=gym.headers["OWNER"]).json()["pages"][0]["status"] == "reconnect"
    meta.error = None
    assert _drain()["added"] == 0  # not due yet
    with TestingSessionLocal() as db:
        db.query(MetaLeadRecord).filter_by(external_id="222").update({"next_attempt_at": datetime.now(timezone.utc) - timedelta(minutes=1)})
        db.commit()
    assert _drain()["added"] == 1


def test_works_without_permission_for_ad_names(meta, gym):
    meta.refuse_ad_fields = True
    _connect(gym)
    assert len(_leads(gym)) == 1


def test_open_lead_gets_a_note_not_a_copy(meta, gym):
    with TestingSessionLocal() as db:
        db.add_all([Lead(workspace_id=gym.id, first_name="Asha", last_name="R", phone="9812345670", source="Walk-in"),
                    Lead(workspace_id=gym.id, first_name="Old", last_name="", phone="+919812345670", source="Walk-in", status=LeadStatus.LOST)])
        db.commit()
    _connect(gym)
    assert len(_leads(gym)) == 2
    with TestingSessionLocal() as db:
        assert db.query(LeadActivity).filter_by(workspace_id=gym.id, title="Answered an Instagram ad").count() == 1


@pytest.mark.parametrize("encoding,sep", [("utf-16", "\t"), ("utf-8", ",")])
def test_import_meta_file(gym, encoding, sep):
    rows = [["id", "created_time", "ad_name", "platform", "full_name", "phone_number", "email"],
            ["l:71", "2026-12-01", "Offer", "ig", "Meena S", "p:+919812345672", "meena@example.com"],
            ["l:72", "2026-12-01", "Offer", "fb", "John", "p:+919812345673", ""],
            ["l:73", "2026-12-01", "Offer", "ig", "Nobody", "", ""],
            ["l:74", "2026-12-01", "Offer", "ig", "<test lead: dummy data for full_name>", "p:<test lead: x>", "test@meta.com"]]
    raw = "\n".join(sep.join(r) for r in rows).encode(encoding)

    def send():
        return client.post(f"{CRM}/import", headers=gym.headers["OWNER"], files={"file": ("leads.csv", raw, "text/csv")}).json()

    assert send() == {"added": 2, "already_added": 0, "skipped": 2}
    assert send() == {"added": 0, "already_added": 2, "skipped": 2}
    assert {(x.first_name, x.phone, x.source) for x in _leads(gym)} == {
        ("Meena", "+919812345672", "Instagram"), ("John", "+919812345673", "Facebook")}


def test_import_refuses_other_files(gym):
    for raw in (b"a,b\n1,2", b"", b"\x89PNG\r\n\x1a\n\x00\x80", b"\xff\xfe\x00"):
        res = client.post(f"{CRM}/import", headers=gym.headers["OWNER"], files={"file": ("x.csv", raw, "text/csv")})
        assert res.status_code == 400, raw
    big = client.post(f"{CRM}/import", headers=gym.headers["OWNER"], files={"file": ("x.csv", b"a" * (2 * 1024 * 1024 + 1), "text/csv")})
    assert big.status_code == 413


def test_roles_and_other_gyms(meta, gym):
    row = _connect(gym)
    other = make_gym("Other Gym")
    assert client.get(CRM, headers=other.headers["OWNER"]).json()["pages"] == []
    assert client.delete(f"{CRM}/{row['id']}", headers=other.headers["OWNER"]).status_code == 404
    member = gym.headers["USER"]
    assert client.get(CRM, headers=member).status_code == 403
    assert client.post(f"{CRM}/import", headers=member, files={"file": ("x.csv", b"phone\n1", "text/csv")}).status_code == 403
    for role in ("MANAGER", "STAFF", "TRAINER", "USER"):
        assert client.post(f"{CRM}/connect", headers=gym.headers[role]).status_code == 403
        assert client.delete(f"{CRM}/{row['id']}", headers=gym.headers[role]).status_code == 403
    assert client.delete(f"{CRM}/{row['id']}", headers=gym.headers["OWNER"]).status_code == 200
    assert ("DELETE", "500/subscribed_apps") in meta.calls
    assert len(_leads(gym)) == 1  # leads stay


def test_webhook_handshake(meta):
    q = {"hub.mode": "subscribe", "hub.challenge": "42", "hub.verify_token": "verify-me"}
    assert client.get(f"{META}/webhook", params=q).text == "42"
    assert client.get(f"{META}/webhook", params={**q, "hub.verify_token": "no"}).status_code == 403
