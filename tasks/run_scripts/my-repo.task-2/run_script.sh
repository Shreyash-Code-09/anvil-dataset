#!/bin/bash
set -e

cd /app

# Create test directory preserving original structure
mkdir -p tasks/task-2

cat > tasks/task-2/task_tests.py << 'ANVIL_TEST_CODE'
import subprocess
import json
import time
import signal
import requests
import pytest

BASE_URL = "http://127.0.0.1:5002"


@pytest.fixture(scope="module", autouse=True)
def start_server():
    proc = subprocess.Popen(
        ["python", "app.py"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    time.sleep(1.5)
    # Pre-register a user for login tests
    requests.post(
        f"{BASE_URL}/api/register",
        json={"username": "testuser", "email": "test@example.com", "password": "mypassword1"},
    )
    yield
    proc.send_signal(signal.SIGTERM)
    proc.wait()


def test_successful_login_returns_200():
    resp = requests.post(
        f"{BASE_URL}/api/login",
        json={"username": "testuser", "password": "mypassword1"},
    )
    assert resp.status_code == 200


def test_successful_login_returns_token():
    resp = requests.post(
        f"{BASE_URL}/api/login",
        json={"username": "testuser", "password": "mypassword1"},
    )
    body = resp.json()
    assert "token" in body
    assert isinstance(body["token"], str)
    assert len(body["token"]) > 0


def test_wrong_password_returns_401():
    resp = requests.post(
        f"{BASE_URL}/api/login",
        json={"username": "testuser", "password": "wrongpass"},
    )
    assert resp.status_code == 401
    assert "error" in resp.json()


def test_nonexistent_user_returns_401():
    resp = requests.post(
        f"{BASE_URL}/api/login",
        json={"username": "ghost", "password": "anything"},
    )
    assert resp.status_code == 401
    assert "error" in resp.json()


def test_missing_password_returns_400():
    resp = requests.post(
        f"{BASE_URL}/api/login",
        json={"username": "testuser"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_missing_username_returns_400():
    resp = requests.post(
        f"{BASE_URL}/api/login",
        json={"password": "mypassword1"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_error_message_does_not_distinguish_user_vs_password():
    resp_no_user = requests.post(
        f"{BASE_URL}/api/login",
        json={"username": "nobody", "password": "x"},
    )
    resp_wrong_pass = requests.post(
        f"{BASE_URL}/api/login",
        json={"username": "testuser", "password": "wrong"},
    )
    assert resp_no_user.json().get("error") == resp_wrong_pass.json().get("error")

ANVIL_TEST_CODE

cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify
import secrets

app = Flask(__name__)
users = {}

@app.route("/api/register", methods=["POST"])
def register():
    data = request.get_json() or {}
    if not all(k in data for k in ("username", "email", "password")):
        return jsonify({"error": "Missing required fields"}), 400
    if data["email"].count("@") != 1:
        return jsonify({"error": "Invalid email format"}), 400
    if len(data["password"]) < 8:
        return jsonify({"error": "Password too short"}), 400
    if data["username"] in users:
        return jsonify({"error": "Username already exists"}), 409
    users[data["username"]] = {"email": data["email"], "password": data["password"]}
    return jsonify({"message": "User registered", "username": data["username"]}), 201

@app.route("/api/login", methods=["POST"])
def login():
    data = request.get_json() or {}
    if not all(k in data for k in ("username", "password")):
        return jsonify({"error": "Missing credentials"}), 400
    user = users.get(data["username"])
    if not user or user["password"] != data["password"]:
        return jsonify({"error": "Invalid credentials"}), 401
    token = secrets.token_hex(16)
    return jsonify({"message": "Login successful", "token": token}), 200

if __name__ == "__main__":
    app.run(port=5002)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-2/task_tests.py 2>&1 || true

