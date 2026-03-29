#!/bin/bash
set -e

cd /app

# Create test directory preserving original structure
mkdir -p tasks/task-1

cat > tasks/task-1/task_tests.py << 'ANVIL_TEST_CODE'
import subprocess
import json
import time
import signal
import requests
import pytest

BASE_URL = "http://127.0.0.1:5001"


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


def test_successful_registration():
    resp = requests.post(
        f"{BASE_URL}/api/register",
        json={"username": "alice", "email": "alice@example.com", "password": "secret123"},
    )
    assert resp.status_code == 201
    body = resp.json()
    assert body.get("username") == "alice"
    assert "message" in body


def test_missing_field_returns_400():
    resp = requests.post(
        f"{BASE_URL}/api/register",
        json={"username": "bob", "email": "bob@example.com"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_invalid_email_returns_400():
    resp = requests.post(
        f"{BASE_URL}/api/register",
        json={"username": "carol", "email": "notanemail", "password": "secret123"},
    )
    assert resp.status_code == 400
    body = resp.json()
    assert "error" in body
    assert "email" in body["error"].lower() or "invalid" in body["error"].lower()


def test_short_password_returns_400():
    resp = requests.post(
        f"{BASE_URL}/api/register",
        json={"username": "dave", "email": "dave@example.com", "password": "short"},
    )
    assert resp.status_code == 400
    body = resp.json()
    assert "error" in body
    assert "password" in body["error"].lower() or "short" in body["error"].lower()


def test_duplicate_username_returns_409():
    requests.post(
        f"{BASE_URL}/api/register",
        json={"username": "eve", "email": "eve@example.com", "password": "password99"},
    )
    resp = requests.post(
        f"{BASE_URL}/api/register",
        json={"username": "eve", "email": "eve2@example.com", "password": "password99"},
    )
    assert resp.status_code == 409
    assert "error" in resp.json()


def test_empty_body_returns_400():
    resp = requests.post(f"{BASE_URL}/api/register", json={})
    assert resp.status_code == 400


def test_response_is_json():
    resp = requests.post(
        f"{BASE_URL}/api/register",
        json={"username": "frank", "email": "frank@example.com", "password": "frank1234"},
    )
    assert resp.headers.get("Content-Type", "").startswith("application/json")

ANVIL_TEST_CODE

cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify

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

if __name__ == "__main__":
    app.run(port=5001)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-1/task_tests.py 2>&1 || true

