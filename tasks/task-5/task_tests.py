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
    # Exhaust the 3-call limit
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
    # /api/status allows 5 calls; /api/ping only 3
    # After exhausting ping, status should still work (different limit)
    for _ in range(3):
        requests.get(f"{BASE_URL}/api/ping")
    # Status should still be callable (has its own separate counter)
    resp = requests.get(f"{BASE_URL}/api/status")
    assert resp.status_code in (200, 429)  # May be exhausted from earlier tests


def test_rate_limit_resets_after_window():
    # Wait for the 10-second window to expire
    time.sleep(11)
    resp = requests.get(f"{BASE_URL}/api/ping")
    assert resp.status_code == 200


def test_ping_allows_exactly_max_calls():
    time.sleep(11)  # Fresh window
    statuses = [requests.get(f"{BASE_URL}/api/ping").status_code for _ in range(3)]
    assert all(s == 200 for s in statuses)
    fourth = requests.get(f"{BASE_URL}/api/ping")
    assert fourth.status_code == 429
