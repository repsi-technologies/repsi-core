from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_latest_release_is_public_and_has_five_notes():
    res = client.get("/api/v1/app/latest")
    assert res.status_code == 200
    body = res.json()
    assert body["version"].count(".") == 2
    assert len(body["notes"]) == 5
    assert body["downloads"]["android"].endswith(".apk")
