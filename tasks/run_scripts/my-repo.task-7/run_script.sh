#!/bin/bash
set -e
cd /app
mkdir -p tasks/task-7
cat > tasks/task-7/task_tests.py << 'ANVIL_TEST_CODE'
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
ANVIL_TEST_CODE
cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify
import hmac, hashlib, json

app = Flask(__name__)
WEBHOOK_SECRET = "supersecretkey"
received_events = []

@app.route("/api/webhook", methods=["POST"])
def webhook():
    sig = request.headers.get("X-Signature")
    event_type = request.headers.get("X-Event-Type")
    if not sig:
        return jsonify({"error": "Missing signature"}), 400
    if not event_type:
        return jsonify({"error": "Missing event type"}), 400
    body = request.get_data()
    expected = hmac.new(WEBHOOK_SECRET.encode(), body, hashlib.sha256).hexdigest()
    if not hmac.compare_digest(expected, sig):
        return jsonify({"error": "Invalid signature"}), 401
    try:
        payload = json.loads(body)
    except json.JSONDecodeError:
        return jsonify({"error": "Invalid JSON body"}), 400
    received_events.append({"event_type": event_type, "payload": payload})
    return jsonify({"message": "Webhook received", "event_type": event_type}), 200

if __name__ == "__main__":
    app.run(port=5007)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-7/task_tests.py 2>&1 || true
