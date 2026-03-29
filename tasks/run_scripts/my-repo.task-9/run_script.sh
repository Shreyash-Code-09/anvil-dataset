#!/bin/bash
set -e
cd /app
mkdir -p tasks/task-9
cat > tasks/task-9/task_tests.py << 'ANVIL_TEST_CODE'
import subprocess
import time
import signal
import requests
import pytest
BASE_URL = "http://127.0.0.1:5009"
VALID_KEY = "key-alpha-001"
VIEWER_KEY = "key-beta-002"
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
def auth_header(key):
    return {"Authorization": f"Bearer {key}"}
def test_valid_key_accesses_stats():
    resp = requests.get(f"{BASE_URL}/api/admin/stats", headers=auth_header(VALID_KEY))
    assert resp.status_code == 200
    assert "stats" in resp.json()
def test_valid_key_injects_user_into_context():
    resp = requests.get(f"{BASE_URL}/api/me", headers=auth_header(VIEWER_KEY))
    assert resp.status_code == 200
    body = resp.json()
    assert body.get("user") == "bob"
    assert body.get("role") == "viewer"
def test_no_auth_header_returns_401():
    resp = requests.get(f"{BASE_URL}/api/admin/stats")
    assert resp.status_code == 401
    assert "error" in resp.json()
def test_wrong_auth_format_returns_401():
    resp = requests.get(
        f"{BASE_URL}/api/admin/stats",
        headers={"Authorization": "Token key-alpha-001"},
    )
    assert resp.status_code == 401
    assert "error" in resp.json()
def test_invalid_api_key_returns_403():
    resp = requests.get(
        f"{BASE_URL}/api/admin/stats",
        headers=auth_header("not-a-real-key"),
    )
    assert resp.status_code == 403
    assert "error" in resp.json()
def test_me_endpoint_also_protected():
    resp = requests.get(f"{BASE_URL}/api/me")
    assert resp.status_code == 401
def test_admin_user_has_admin_role():
    resp = requests.get(f"{BASE_URL}/api/me", headers=auth_header(VALID_KEY))
    assert resp.status_code == 200
    assert resp.json().get("role") == "admin"
def test_empty_bearer_token_returns_403_or_401():
    resp = requests.get(
        f"{BASE_URL}/api/admin/stats",
        headers={"Authorization": "Bearer "},
    )
    assert resp.status_code in (401, 403)
ANVIL_TEST_CODE
cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify, g
import functools

app = Flask(__name__)
API_KEYS = {
    "key-alpha-001": {"user": "alice", "role": "admin"},
    "key-beta-002":  {"user": "bob",   "role": "viewer"},
    "key-gamma-003": {"user": "carol", "role": "editor"},
}

def require_api_key(f):
    @functools.wraps(f)
    def wrapper(*args, **kwargs):
        auth = request.headers.get("Authorization")
        if not auth:
            return jsonify({"error": "Authorization header required"}), 401
        if not auth.startswith("Bearer "):
            return jsonify({"error": "Invalid authorization format"}), 401
        key = auth[7:]
        if not key or key not in API_KEYS:
            return jsonify({"error": "Invalid API key"}), 403
        g.current_user = API_KEYS[key]
        return f(*args, **kwargs)
    return wrapper

@app.route("/api/admin/stats", methods=["GET"])
@require_api_key
def stats():
    return jsonify({"stats": "some data", "user": g.current_user["user"]}), 200

@app.route("/api/me", methods=["GET"])
@require_api_key
def me():
    return jsonify({"user": g.current_user["user"], "role": g.current_user["role"]}), 200

if __name__ == "__main__":
    app.run(port=5009)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-9/task_tests.py 2>&1 || true
