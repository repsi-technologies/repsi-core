"""Connect your own AI: keys stay secret, calls use the person's key, unsafe endpoints are refused."""
import json

import httpx
import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.models.ai import UserAiConnection
from app.services import ai_connection
from tests.conftest import TestingSessionLocal

client = TestClient(app)
pytestmark = pytest.mark.usefixtures("adult_users")


def _independent(email: str) -> dict[str, str]:
    res = client.post("/api/v1/auth/register/member", json={
        "full_name": "Own Key", "email": email, "password": "Password123!", "account_type": "independent",
    })
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


class _Resp:
    def __init__(self, status: int, payload: dict):
        self.status_code, self._payload = status, payload

    def json(self):
        return self._payload


def test_gemini_key_is_hidden_used_and_removed(monkeypatch):
    h = _independent("ownkey-gemini@example.com")
    assert client.get("/api/v1/ai/connection", headers=h).json() == {"connected": False}

    r = client.put("/api/v1/ai/connection", headers=h, json={
        "provider": "gemini", "model": "gemini-2.5-flash", "api_key": "AIzaSy-test-secret-9876",
    })
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["connected"] and body["key_hint"] == "9876"
    assert "AIzaSy" not in json.dumps(body)

    with TestingSessionLocal() as db:
        row = db.query(UserAiConnection).one()
        assert "AIzaSy" not in row.api_key_encrypted
        assert ai_connection.decrypt_key(row.api_key_encrypted) == "AIzaSy-test-secret-9876"

    seen = {}

    def fake_post(url, headers=None, json=None, timeout=None, **_):
        seen["url"], seen["key"] = url, headers.get("x-goog-api-key")
        text = '{"ok": true}' if "Return exactly" in json["contents"][0]["parts"][0]["text"] else \
            '{"answer": "Use dumbbells.", "tips": ["Keep elbows tucked"]}'
        return _Resp(200, {"candidates": [{"content": {"parts": [{"text": text}]}}], "usageMetadata": {}})

    monkeypatch.setattr(httpx, "post", fake_post)
    r = client.post("/api/v1/ai/connection/test", headers=h)
    assert r.status_code == 200 and r.json()["ok"], r.text
    assert seen["key"] == "AIzaSy-test-secret-9876"
    assert "gemini-2.5-flash" in seen["url"]

    status = client.get("/api/v1/ai/status", headers=h).json()
    assert status["own_connection"]["connected"] is True

    r = client.delete("/api/v1/ai/connection", headers=h)
    assert r.status_code == 200
    assert client.get("/api/v1/ai/connection", headers=h).json() == {"connected": False}


def test_openai_compatible_endpoint_must_be_public_https():
    h = _independent("ownkey-openai@example.com")
    for url in ["http://api.example.com/v1", "https://127.0.0.1/v1", "https://localhost/v1", "https://user:pw@api.openai.com/v1"]:
        r = client.put("/api/v1/ai/connection", headers=h, json={
            "provider": "openai_compatible", "model": "gpt-4o-mini", "api_key": "sk-test-123456789", "base_url": url,
        })
        assert r.status_code == 400, (url, r.text)


def test_account_deletion_erases_the_key():
    h = _independent("ownkey-delete@example.com")
    r = client.put("/api/v1/ai/connection", headers=h, json={
        "provider": "gemini", "model": "gemini-2.5-flash", "api_key": "AIzaSy-delete-me-0000",
    })
    assert r.status_code == 200
    with TestingSessionLocal() as db:
        uid = db.query(UserAiConnection).order_by(UserAiConnection.created_at.desc()).first().user_id
    r = client.request("DELETE", "/api/v1/auth/me", headers=h, json={"password": "Password123!", "confirm": "DELETE"})
    assert r.status_code == 200, r.text
    with TestingSessionLocal() as db:
        assert db.query(UserAiConnection).filter(UserAiConnection.user_id == uid).count() == 0


def test_food_photo_matches_catalog_and_scales_macros(monkeypatch):
    import base64

    h = _independent("ownkey-photo@example.com")
    client.put("/api/v1/ai/connection", headers=h, json={
        "provider": "gemini", "model": "gemini-2.5-flash", "api_key": "AIzaSy-photo-key-1111",
    })

    def fake_post(url, headers=None, json=None, timeout=None, **_):
        parts = json["contents"][0]["parts"]
        assert any("inline_data" in p for p in parts), "photo must be sent to the model"
        text = '{"items": [{"name": "Ven Pongal", "grams": 300, "confidence": "high"}, {"name": "Coconut Chutney", "grams": 40, "confidence": "medium"}]}'
        return _Resp(200, {"candidates": [{"content": {"parts": [{"text": text}]}}], "usageMetadata": {}})

    monkeypatch.setattr(httpx, "post", fake_post)
    img = base64.b64encode(b"\xff\xd8\xff\xe0" + b"0" * 400).decode()
    r = client.post("/api/v1/ai/food-photo", headers=h, json={"image_base64": img, "mime_type": "image/jpeg"})
    assert r.status_code == 200, r.text
    items = r.json()["items"]
    pongal = items[0]
    assert pongal["food"]["name"] == "Ven Pongal"
    # catalog: 310 kcal per 200 g -> 300 g is 1.5 servings
    assert pongal["servings"] == 1.5 and pongal["calories"] == 465
    assert items[1]["food"]["name"] == "Coconut Chutney"


def test_food_search_finds_local_names():
    h = _independent("food-search@example.com")
    names = lambda q, **kw: [f["name"] for f in client.get("/api/v1/personal/foods", headers=h, params={"search": q, **kw}).json()]
    assert "Ven Pongal" in names("pongal")
    assert "Sakkarai Pongal (Sweet Pongal)" in names("pongal")
    assert names("pongal")[0] in ("Ven Pongal", "Pongal with Vada")
    assert any("Biryani" in n for n in names("biriyani"))
    assert any("Idli" in n for n in names("idly"))
    # A cuisine chip that doesn't have the dish still finds it.
    assert "Ven Pongal" in names("pongal", region="kerala")
    assert any("Pizza" in n for n in names("pizza"))


def test_platform_falls_back_to_free_provider_when_gemini_fails(monkeypatch):
    """Gemini billing error (402) -> Groq answers; with no key at all, the standard answer is used."""
    from app.core.config import settings
    from app.services import ai_core

    monkeypatch.setattr(settings, "AI_ENABLED", True)
    monkeypatch.setattr(settings, "GEMINI_API_KEY", "platform-gemini")
    monkeypatch.setattr(settings, "GROQ_API_KEY", "platform-groq")
    for k in ("OPENROUTER_API_KEY", "CEREBRAS_API_KEY", "MISTRAL_API_KEY"):
        monkeypatch.setattr(settings, k, "")
    calls = []

    def fake_post(url, headers=None, json=None, timeout=None, **kw):
        calls.append(url)
        if "generativelanguage" in url:
            return _Resp(402, {})
        assert url == "https://api.groq.com/openai/v1/chat/completions"
        assert headers["Authorization"] == "Bearer platform-groq"
        return _Resp(200, {"choices": [{"message": {"content": '{"tip": "Drink water"}'}}],
                           "usage": {"prompt_tokens": 5, "completion_tokens": 3}})

    monkeypatch.setattr(httpx, "post", fake_post)
    db = TestingSessionLocal()
    try:
        ctx = ai_core.AiContext(workspace_id=None, user_id=None, role="owner")
        res = ai_core.run(db, ctx, "test_feature", system="Answer in JSON.", prompt="tip?",
                          validate=lambda d: {"tip": str(d["tip"])}, fallback=lambda: {"tip": "standard"})
        assert res.source == "ai" and res.data == {"tip": "Drink water"}
        assert res.model.startswith("groq:")
        assert sum("generativelanguage" in c for c in calls) == 2  # both Gemini models tried first

        monkeypatch.setattr(settings, "GEMINI_API_KEY", "")
        monkeypatch.setattr(settings, "GROQ_API_KEY", "")
        res = ai_core.run(db, ctx, "test_feature", system="JSON", prompt="tip?",
                          validate=lambda d: d, fallback=lambda: {"tip": "standard"})
        assert res.source == "fallback" and res.data == {"tip": "standard"}
    finally:
        db.close()
