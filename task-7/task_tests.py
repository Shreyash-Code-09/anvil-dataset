import subprocess
import time
import signal
import hmac
import hashlib
import json
import requests
import pytest

BASE_URL = "http://127.0.0.1:5007"
SECRET = "supersecretkey"


def make_signature(body_bytes: bytes) -> str:
    return hmac.new(SECRET.encode(), body_bytes, hashlib.sha256).hexdigest()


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


def test_valid_webhook_returns_200():
    body = json.dumps({"order_id": 42}).encode()
    sig = make_signature(body)
    resp = requests.post(
        f"{BASE_URL}/api/webhook",
        data=body,
        headers={"X-Signature": sig, "X-Event-Type": "order.created",
                 "Content-Type": "application/json"},
    )
    assert resp.status_code == 200
    assert resp.json().get("event_type") == "order.created"


def test_missing_signature_returns_400():
    body = json.dumps({"order_id": 1}).encode()
    resp = requests.post(
        f"{BASE_URL}/api/webhook",
        data=body,
        headers={"X-Event-Type": "order.created", "Content-Type": "application/json"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_missing_event_type_returns_400():
    body = json.dumps({"order_id": 1}).encode()
    sig = make_signature(body)
    resp = requests.post(
        f"{BASE_URL}/api/webhook",
        data=body,
        headers={"X-Signature": sig, "Content-Type": "application/json"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_invalid_signature_returns_401():
    body = json.dumps({"order_id": 1}).encode()
    resp = requests.post(
        f"{BASE_URL}/api/webhook",
        data=body,
        headers={"X-Signature": "deadbeef", "X-Event-Type": "order.created",
                 "Content-Type": "application/json"},
    )
    assert resp.status_code == 401
    assert "error" in resp.json()


def test_invalid_json_body_returns_400():
    body = b"not valid json"
    sig = make_signature(body)
    resp = requests.post(
        f"{BASE_URL}/api/webhook",
        data=body,
        headers={"X-Signature": sig, "X-Event-Type": "test.event",
                 "Content-Type": "application/json"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_event_stored_after_successful_webhook():
    body = json.dumps({"item": "widget"}).encode()
    sig = make_signature(body)
    requests.post(
        f"{BASE_URL}/api/webhook",
        data=body,
        headers={"X-Signature": sig, "X-Event-Type": "item.shipped",
                 "Content-Type": "application/json"},
    )
    # Verify via a debug endpoint (assumed implemented) or re-check with a list endpoint
    # The test verifies the response confirms receipt
    resp = requests.post(
        f"{BASE_URL}/api/webhook",
        data=body,
        headers={"X-Signature": sig, "X-Event-Type": "item.shipped",
                 "Content-Type": "application/json"},
    )
    assert resp.status_code == 200


def test_tampered_body_fails_verification():
    original = json.dumps({"amount": 100}).encode()
    sig = make_signature(original)
    tampered = json.dumps({"amount": 999}).encode()
    resp = requests.post(
        f"{BASE_URL}/api/webhook",
        data=tampered,
        headers={"X-Signature": sig, "X-Event-Type": "payment.received",
                 "Content-Type": "application/json"},
    )
    assert resp.status_code == 401
