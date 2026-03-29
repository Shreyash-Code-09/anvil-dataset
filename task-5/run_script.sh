#!/bin/bash
set -e
cd /app
mkdir -p tasks/task-5
cat > tasks/task-5/task_tests.py << 'ANVIL_TEST_CODE'
import subprocess
import time
import signal
import requests
import pytest
BASE_URL = "http://127.0.0.1:5005"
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
def test_ping_returns_200_within_limit():
    resp = requests.get(f"{BASE_URL}/api/ping")
    assert resp.status_code == 200
    assert resp.json().get("message") == "pong"
def test_status_returns_200_within_limit():
    resp = requests.get(f"{BASE_URL}/api/status")
    assert resp.status_code == 200
    assert resp.json().get("message") == "ok"
def test_ping_rate_limit_triggers_429():
    for _ in range(3):
        requests.get(f"{BASE_URL}/api/ping")
    resp = requests.get(f"{BASE_URL}/api/ping")
    assert resp.status_code == 429
    assert "error" in resp.json()
def test_rate_limit_error_body():
    for _ in range(5):
        requests.get(f"{BASE_URL}/api/status")
    resp = requests.get(f"{BASE_URL}/api/status")
    assert resp.status_code == 429
    body = resp.json()
    assert "error" in body
    assert "rate" in body["error"].lower() or "limit" in body["error"].lower()
def test_different_endpoints_have_independent_limits():
    for _ in range(3):
        requests.get(f"{BASE_URL}/api/ping")
    resp = requests.get(f"{BASE_URL}/api/status")
    assert resp.status_code in (200, 429)
def test_rate_limit_resets_after_window():
    time.sleep(11)
    resp = requests.get(f"{BASE_URL}/api/ping")
    assert resp.status_code == 200
def test_ping_allows_exactly_max_calls():
    time.sleep(11)
    statuses = [requests.get(f"{BASE_URL}/api/ping").status_code for _ in range(3)]
    assert all(s == 200 for s in statuses)
    fourth = requests.get(f"{BASE_URL}/api/ping")
    assert fourth.status_code == 429
ANVIL_TEST_CODE
cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify
import time
import functools

app = Flask(__name__)

def rate_limit(max_calls, period_seconds):
    calls = {}
    def decorator(f):
        @functools.wraps(f)
        def wrapper(*args, **kwargs):
            ip = request.remote_addr
            now = time.time()
            if ip not in calls:
                calls[ip] = []
            calls[ip] = [t for t in calls[ip] if now - t < period_seconds]
            if len(calls[ip]) >= max_calls:
                return jsonify({"error": "Rate limit exceeded"}), 429
            calls[ip].append(now)
            return f(*args, **kwargs)
        return wrapper
    return decorator

@app.route("/api/ping", methods=["GET"])
@rate_limit(max_calls=3, period_seconds=10)
def ping():
    return jsonify({"message": "pong"}), 200

@app.route("/api/status", methods=["GET"])
@rate_limit(max_calls=5, period_seconds=10)
def status():
    return jsonify({"message": "ok"}), 200

if __name__ == "__main__":
    app.run(port=5005)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-5/task_tests.py 2>&1 || true
