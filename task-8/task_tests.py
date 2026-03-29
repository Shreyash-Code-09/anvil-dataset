import subprocess
import time
import signal
import requests
import pytest

BASE_URL = "http://127.0.0.1:5008"
VALID_ID = 1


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


def test_patch_display_name_returns_200():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"display_name": "New Name"},
    )
    assert resp.status_code == 200
    assert resp.json()["display_name"] == "New Name"


def test_patch_preserves_unchanged_fields():
    original = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={}).json()
    requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={"display_name": "Changed"})
    updated = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={}).json()
    assert updated["bio"] == original["bio"]
    assert updated["is_public"] == original["is_public"]


def test_nonexistent_profile_returns_404():
    resp = requests.patch(f"{BASE_URL}/api/profiles/99999", json={"display_name": "X"})
    assert resp.status_code == 404
    assert "error" in resp.json()


def test_updating_id_returns_400():
    resp = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={"id": 999})
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_bio_too_long_returns_400():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"bio": "x" * 301},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_invalid_website_scheme_returns_400():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"website": "http://notallowed.com"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_valid_website_accepted():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"website": "https://example.com"},
    )
    assert resp.status_code == 200
    assert resp.json()["website"] == "https://example.com"


def test_is_public_string_returns_400():
    resp = requests.patch(
        f"{BASE_URL}/api/profiles/{VALID_ID}",
        json={"is_public": "true"},
    )
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_empty_body_returns_profile_unchanged():
    before = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={}).json()
    after = requests.patch(f"{BASE_URL}/api/profiles/{VALID_ID}", json={}).json()
    assert before == after
