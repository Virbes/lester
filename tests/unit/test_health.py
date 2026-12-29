from fastapi.testclient import TestClient

from lester.serving.main import app


def test_live() -> None:
    response = TestClient(app).get("/health/live")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}
