#!/bin/bash
set -e

cd /app

# Create test directory preserving original structure
mkdir -p tasks/task-11

cat > tasks/task-11/task_tests.py << 'ANVIL_TEST_CODE'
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

python3 -m pytest -v tasks/task-11/task_tests.py 2>&1 || true
