#!/bin/bash
set -e
cd /app
mkdir -p tasks/task-3
cat > tasks/task-3/task_tests.py << 'ANVIL_TEST_CODE'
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
ANVIL_TEST_CODE
cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify

app = Flask(__name__)
notes = {}
next_id = 1

@app.route("/api/notes", methods=["POST"])
def create_note():
    global next_id
    data = request.get_json() or {}
    if not data.get("title"):
        return jsonify({"error": "Title is required"}), 400
    note = {"id": next_id, "title": data["title"], "content": data.get("content", "")}
    notes[next_id] = note
    next_id += 1
    return jsonify(note), 201

@app.route("/api/notes", methods=["GET"])
def list_notes():
    return jsonify(list(notes.values())), 200

@app.route("/api/notes/<int:note_id>", methods=["GET"])
def get_note(note_id):
    note = notes.get(note_id)
    if not note:
        return jsonify({"error": "Note not found"}), 404
    return jsonify(note), 200

@app.route("/api/notes/<int:note_id>", methods=["DELETE"])
def delete_note(note_id):
    if note_id not in notes:
        return jsonify({"error": "Note not found"}), 404
    del notes[note_id]
    return jsonify({"message": "Note deleted"}), 200

if __name__ == "__main__":
    app.run(port=5003)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-3/task_tests.py 2>&1 || true
