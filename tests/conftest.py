import pytest
from fastapi.testclient import TestClient


@pytest.fixture()
def client(tmp_path, monkeypatch):
    monkeypatch.setenv("NOTES_DB", str(tmp_path / "test-notes.db"))
    from app.main import app

    with TestClient(app) as test_client:
        yield test_client
