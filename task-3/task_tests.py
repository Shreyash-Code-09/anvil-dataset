import subprocess
import time
import signal
import requests
import pytest

BASE_URL = "http://127.0.0.1:5003"


@pytest.fixture(scope="module", autouse=True)
def start_server():
    proc = subprocess.Popen(
        ["python", "app.py"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    time.sleep(1.5)
    yield
    proc.send_signal(signal.SIGTERM)
    proc.wait()


def test_create_note_returns_201():
    resp = requests.post(f"{BASE_URL}/api/notes", json={"title": "First Note", "content": "Hello"})
    assert resp.status_code == 201
    body = resp.json()
    assert "id" in body
    assert body["title"] == "First Note"


def test_create_note_without_content_defaults_empty():
    resp = requests.post(f"{BASE_URL}/api/notes", json={"title": "No Content"})
    assert resp.status_code == 201
    assert resp.json().get("content", "") == ""


def test_create_note_missing_title_returns_400():
    resp = requests.post(f"{BASE_URL}/api/notes", json={"content": "no title"})
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_list_notes_returns_200_and_array():
    resp = requests.get(f"{BASE_URL}/api/notes")
    assert resp.status_code == 200
    assert isinstance(resp.json(), list)


def test_get_existing_note_returns_200():
    create_resp = requests.post(f"{BASE_URL}/api/notes", json={"title": "Gettable", "content": "yes"})
    note_id = create_resp.json()["id"]
    resp = requests.get(f"{BASE_URL}/api/notes/{note_id}")
    assert resp.status_code == 200
    assert resp.json()["id"] == note_id


def test_get_nonexistent_note_returns_404():
    resp = requests.get(f"{BASE_URL}/api/notes/99999")
    assert resp.status_code == 404
    assert "error" in resp.json()


def test_delete_note_returns_200():
    create_resp = requests.post(f"{BASE_URL}/api/notes", json={"title": "Deletable"})
    note_id = create_resp.json()["id"]
    resp = requests.delete(f"{BASE_URL}/api/notes/{note_id}")
    assert resp.status_code == 200
    assert "message" in resp.json()


def test_deleted_note_not_accessible():
    create_resp = requests.post(f"{BASE_URL}/api/notes", json={"title": "Gone"})
    note_id = create_resp.json()["id"]
    requests.delete(f"{BASE_URL}/api/notes/{note_id}")
    resp = requests.get(f"{BASE_URL}/api/notes/{note_id}")
    assert resp.status_code == 404


def test_delete_nonexistent_note_returns_404():
    resp = requests.delete(f"{BASE_URL}/api/notes/88888")
    assert resp.status_code == 404
