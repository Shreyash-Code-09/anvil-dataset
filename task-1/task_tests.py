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
