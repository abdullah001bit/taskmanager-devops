import pytest


def create(client, **fields):
    response = client.post("/api/tasks", json={"title": "Write docs", **fields})
    assert response.status_code == 201
    return response.json()


def test_create_uses_defaults(client):
    task = create(client)
    assert task["title"] == "Write docs"
    assert task["description"] == ""
    assert task["status"] == "todo"


@pytest.mark.parametrize(
    "payload",
    [{}, {"title": ""}, {"title": "   "}, {"title": "x" * 201}, {"title": "a", "status": "nope"}],
)
def test_create_rejects_invalid_payload(client, payload):
    assert client.post("/api/tasks", json=payload).status_code == 422


def test_list_is_newest_first(client):
    create(client, title="first")
    create(client, title="second")
    assert [t["title"] for t in client.get("/api/tasks").json()] == ["second", "first"]


def test_list_filters_and_paginates(client):
    create(client, title="a", status="done")
    create(client, title="b")
    create(client, title="c", status="done")
    done = client.get("/api/tasks", params={"status": "done"}).json()
    assert [t["title"] for t in done] == ["c", "a"]
    page = client.get("/api/tasks", params={"limit": 1, "offset": 1}).json()
    assert [t["title"] for t in page] == ["b"]


def test_update_changes_only_sent_fields(client):
    task = create(client, description="keep me")
    response = client.patch(f"/api/tasks/{task['id']}", json={"status": "in_progress"})
    assert response.status_code == 200
    updated = response.json()
    assert updated["status"] == "in_progress"
    assert updated["description"] == "keep me"
    assert updated["updated_at"] > task["updated_at"]


def test_update_rejects_null_title(client):
    task = create(client)
    assert client.patch(f"/api/tasks/{task['id']}", json={"title": None}).status_code == 422


def test_delete_removes_task(client):
    url = f"/api/tasks/{create(client)['id']}"
    assert client.delete(url).status_code == 204
    assert client.get(url).status_code == 404


@pytest.mark.parametrize("method", ["get", "delete"])
def test_missing_task_returns_404(client, method):
    assert getattr(client, method)("/api/tasks/999").status_code == 404
