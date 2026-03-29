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
