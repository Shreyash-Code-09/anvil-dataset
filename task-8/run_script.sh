#!/bin/bash
set -e
cd /app
mkdir -p tasks/task-8
cat > tasks/task-8/task_tests.py << 'ANVIL_TEST_CODE'
import subprocess
import time
import signal
import requests
import pytest
BASE_URL = "http://127.0.0.1:5008"
VALID_ID = 1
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
def test_patch_display_name_returns_200():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"display_name": "New Name"},
    )
    assert resp.status_code == 200
    assert resp.json()["display_name"] == "New Name"
def test_patch_preserves_unchanged_fields():
    original = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={}).json()
    requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={"display_name": "Changed"})
    updated = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={}).json()
    assert updated["bio"] == original["bio"]
    assert updated["is_public"] == original["is_public"]
def test_nonexistent_profile_returns_404():
    resp = requests.patch(f"{BASE_URL}/api/profiles/99999", json={"display_name": "X"})
    assert resp.status_code == 404
    assert "error" in resp.json()
def test_updating_id_returns_400():
    resp = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={"id": 999})
    assert resp.status_code == 400
    assert "error" in resp.json()
def test_bio_too_long_returns_400():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"bio": "x" * 301},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()
def test_invalid_website_scheme_returns_400():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"website": "http://notallowed.com"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()
def test_valid_website_accepted():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"website": "https://example.com"},
    )
    assert resp.status_code == 200
    assert resp.json()["website"] == "https://example.com"
def test_is_public_string_returns_400():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"is_public": "true"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()
def test_empty_body_returns_profile_unchanged():
    before = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={}).json()
    after = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={}).json()
    assert before == after
ANVIL_TEST_CODE
cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify

app = Flask(__name__)
profiles = {
    1: {"id": 1, "display_name": "Alice", "bio": "Hello", "website": "https://alice.com", "is_public": True},
    2: {"id": 2, "display_name": "Bob",   "bio": "Hi",    "website": "https://bob.com",   "is_public": False},
    3: {"id": 3, "display_name": "Carol", "bio": "Hey",   "website": "https://carol.com", "is_public": True},
}

@app.route("/api/profiles/<int:user_id>", methods=["PATCH"])
def update_profile(user_id):
    if user_id not in profiles:
        return jsonify({"error": "Profile not found"}), 404
    data = request.get_json() or {}
    if "id" in data:
        return jsonify({"error": "Cannot update id field"}), 400
    if "bio" in data and len(data["bio"]) > 300:
        return jsonify({"error": "Bio exceeds 300 characters"}), 400
    if "website" in data and not data["website"].startswith("https://"):
        return jsonify({"error": "Website must start with https://"}), 400
    if "is_public" in data and not isinstance(data["is_public"], bool):
        return jsonify({"error": "is_public must be a boolean"}), 400
    profiles[user_id].update(data)
    return jsonify(profiles[user_id]), 200

if __name__ == "__main__":
    app.run(port=5008)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-8/task_tests.py 2>&1 || true
