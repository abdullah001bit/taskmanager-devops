import json
import logging

from fastapi.testclient import TestClient
from sqlalchemy import create_engine

from app import main
from app.db import get_session
from app.observability import JsonFormatter


def test_health_and_ready(client):
    assert client.get("/health").json() == {"status": "ok"}
    assert client.get("/ready").json() == {"status": "ready"}


def test_ready_fails_but_health_passes_without_database(client, monkeypatch):
    # Port 1 refuses connections, like a stopped database.
    broken = create_engine("postgresql+psycopg://x@127.0.0.1:1/x")
    monkeypatch.setattr(main, "engine", broken)
    assert client.get("/ready").status_code == 503
    assert client.get("/health").status_code == 200


def test_metrics_use_route_template(client):
    client.get("/api/tasks/12345")
    body = client.get("/metrics").text
    assert 'path="/api/tasks/{task_id}",status="404"' in body
    assert "12345" not in body
    assert 'path="/health"' not in body


def test_unhandled_error_is_counted_as_500(monkeypatch):
    def boom():
        raise RuntimeError("boom")

    monkeypatch.setitem(main.app.dependency_overrides, get_session, boom)
    client = TestClient(main.app, raise_server_exceptions=False)
    assert client.get("/api/tasks").status_code == 500
    assert 'path="/api/tasks",status="500"' in client.get("/metrics").text


def test_log_lines_are_json():
    record = logging.makeLogRecord({"msg": "hi", "levelname": "INFO", "fields": {"status": 200}})
    entry = json.loads(JsonFormatter().format(record))
    assert entry["message"] == "hi"
    assert entry["status"] == 200
