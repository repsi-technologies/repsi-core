"""The repsi.app blog (written by super admins, read by everyone) and the website's forms."""
from datetime import datetime, timedelta, timezone

import pytest

from app.core.config import settings
from app.core.rate_limit import reset_rate_limits
from tests.test_shop import API, _solo, _superadmin, client
from tests.test_superadmin_control_center import hdr, make_admin

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
BODY = "## Renewals\n\nCall members a week before their plan ends, and again on the day it ends."


def _post(admin, **kw):
    res = client.post(f"{API}/superadmin/blog", headers=admin, json={"title": "How to keep members", "body": BODY, **kw})
    assert res.status_code == 201, res.text
    return res.json()


def _public(slug):
    return client.get(f"{API}/blog/posts/{slug}")


def _listed(**params):
    return [p["slug"] for p in client.get(f"{API}/blog/posts", params={"page_size": 100, **params}).json()["items"]]


def test_a_post_is_public_only_while_published():
    admin = _superadmin()
    post = _post(admin, title="Draft to live")
    assert post["slug"] == "draft-to-live" and post["state"] == "draft"
    assert _public(post["slug"]).status_code == 404 and post["slug"] not in _listed()

    url = f"{API}/superadmin/blog/{post['id']}"
    live = client.put(url, headers=admin, json={"title": "Draft to live", "body": BODY, "status": "published"}).json()
    assert live["state"] == "published" and live["published_at"].endswith("Z")
    shown = _public(post["slug"]).json()
    assert shown["body"] == BODY and "views" not in shown and "status" not in shown
    assert post["slug"] in _listed()

    # A new title keeps the address, so links people already shared still work.
    renamed = client.put(url, headers=admin, json={"title": "A better title", "body": BODY, "status": "published"}).json()
    assert renamed["slug"] == "draft-to-live" and renamed["published_at"] == live["published_at"]

    assert client.delete(url, headers=admin).status_code == 409
    client.put(url, headers=admin, json={"title": "A better title", "body": BODY, "status": "draft"})
    assert _public(post["slug"]).status_code == 404
    assert client.delete(url, headers=admin).status_code == 204


def test_a_scheduled_post_waits_for_its_time():
    admin = _superadmin()
    india = timezone(timedelta(hours=5, minutes=30))
    later = (datetime.now(india) + timedelta(hours=1)).isoformat()
    post = _post(admin, title="Tomorrow's news", status="published", published_at=later)
    assert post["state"] == "scheduled" and _public(post["slug"]).status_code == 404 and post["slug"] not in _listed()
    earlier = (datetime.now(india) - timedelta(minutes=1)).isoformat()
    client.put(f"{API}/superadmin/blog/{post['id']}", headers=admin,
               json={"title": post["title"], "body": BODY, "status": "published", "published_at": earlier})
    assert _public(post["slug"]).status_code == 200


def test_addresses_are_unique_and_plain():
    admin = _superadmin()
    first, second = _post(admin, title="Same Title!"), _post(admin, title="Same Title!")
    assert (first["slug"], second["slug"]) == ("same-title", "same-title-2")
    bad = lambda **kw: client.post(f"{API}/superadmin/blog", headers=admin, json={"title": "Something", "body": BODY, **kw}).status_code  # noqa: E731
    assert bad(slug="same-title") == 409
    assert bad(slug="../admin") == 422 and bad(slug="Upper") == 422
    assert bad(title="உடற்பயிற்சி") == 422  # no English letters to build an address from
    assert _post(admin, title="உடற்பயிற்சி", slug="tamil-post")["title"] == "உடற்பயிற்சி"
    assert bad(cover_url="javascript:alert(1)") == 422 and bad(cover_url="http://x.example/a.png") == 422
    assert bad(body="Too short", status="published") == 422


def test_search_category_related_and_views():
    admin = _superadmin()
    a = _post(admin, title="Percent 100% offers", category="Offers", status="published")
    b = _post(admin, title="Another offer", category="Offers", status="published")
    _post(admin, title="Hidden offer draft", category="Secret drafts")
    assert a["slug"] in _listed(search="100%") and b["slug"] not in _listed(search="100%")
    assert set(_listed(category="Offers")) == {a["slug"], b["slug"]}
    assert "Secret drafts" not in client.get(f"{API}/blog/posts").json()["categories"]
    assert _public(a["slug"]).json()["related"][0]["slug"] == b["slug"]
    client.post(f"{API}/blog/posts/{a['slug']}/view")
    views = {p["slug"]: p["views"] for p in client.get(f"{API}/superadmin/blog", headers=admin).json()}
    assert views[a["slug"]] == 1 and views[b["slug"]] == 0


def test_cover_pictures():
    admin = _superadmin()
    up = client.post(f"{API}/superadmin/blog/images", headers=admin, files={"file": ("a.png", PNG, "image/png")})
    assert up.status_code == 201, up.text
    assert _post(admin, title="With a cover", cover_url=up.json()["url"])["cover_url"] == up.json()["url"]
    assert client.get(up.json()["url"]).content == PNG
    assert client.post(f"{API}/superadmin/blog/images", headers=admin,
                       files={"file": ("a.png", b"<svg onload=alert(1)>", "image/png")}).status_code == 415


def test_who_may_write_the_blog():
    solo, writer, support = _solo(), hdr(make_admin(preset="content_manager")), hdr(make_admin(preset="support_agent"))
    body = {"title": "Not allowed", "body": BODY}
    assert client.post(f"{API}/superadmin/blog", json=body).status_code == 401
    assert client.post(f"{API}/superadmin/blog", headers=solo, json=body).status_code == 403
    assert client.post(f"{API}/superadmin/blog", headers=support, json=body).status_code == 403
    assert client.get(f"{API}/superadmin/blog", headers=support).status_code == 403
    assert client.post(f"{API}/superadmin/blog", headers=writer, json={**body, "title": "Allowed"}).status_code == 201
    assert client.get(f"{API}/superadmin/inbox", headers=writer).status_code == 403


def test_website_forms_reach_the_inbox(monkeypatch):
    admin = _superadmin()
    form = {"kind": "partner", "name": "Asha", "email": "asha@example.com", "phone": "98765 43210",
            "subject": "Gym consultant", "details": {"Company": "Asha Fitness", "Empty": " "}}
    assert client.post(f"{API}/site/messages", json=form).status_code == 201
    assert client.post(f"{API}/site/messages", json={**form, "email": "nope"}).status_code == 422
    assert client.post(f"{API}/site/messages", json={**form, "details": {"a": "x" * 4001}}).status_code == 422
    assert client.get(f"{API}/superadmin/inbox").status_code == 401

    mine = next(m for m in client.get(f"{API}/superadmin/inbox?status=new", headers=admin).json() if m["name"] == "Asha")
    assert mine["details"] == {"Company": "Asha Fitness"}
    tasks = client.get(f"{API}/superadmin/control/tasks", headers=admin).json()["tasks"]
    assert next(t for t in tasks if t["key"] == "site_messages")["count"] >= 1
    url = f"{API}/superadmin/inbox/{mine['id']}"
    assert client.patch(url, headers=admin, json={"status": "contacted", "note": "Called"}).json()["note"] == "Called"
    assert client.delete(url, headers=admin).status_code == 204
    assert all(m["id"] != mine["id"] for m in client.get(f"{API}/superadmin/inbox", headers=admin).json())

    monkeypatch.setattr(settings, "RATE_LIMITS_ENABLED", True)
    reset_rate_limits()
    codes = [client.post(f"{API}/site/messages", json=form).status_code for _ in range(6)]
    reset_rate_limits()
    assert codes == [201] * 5 + [429]
