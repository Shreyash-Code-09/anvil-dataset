import subprocess
import time
import signal
import requests
import pytest

BASE_URL = "http://127.0.0.1:5004"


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


def test_default_pagination_returns_10_items():
    resp = requests.get(f"{BASE_URL}/api/products")
    assert resp.status_code == 200
    body = resp.json()
    assert len(body["items"]) == 10
    assert body["page"] == 1
    assert body["per_page"] == 10


def test_total_reflects_all_products():
    resp = requests.get(f"{BASE_URL}/api/products")
    assert resp.json()["total"] == 25


def test_second_page_returns_correct_items():
    resp = requests.get(f"{BASE_URL}/api/products?page=2&per_page=10")
    body = resp.json()
    assert resp.status_code == 200
    assert body["page"] == 2
    assert len(body["items"]) == 10


def test_last_partial_page():
    resp = requests.get(f"{BASE_URL}/api/products?page=3&per_page=10")
    body = resp.json()
    assert resp.status_code == 200
    assert len(body["items"]) == 5


def test_page_beyond_last_returns_empty_items():
    resp = requests.get(f"{BASE_URL}/api/products?page=100&per_page=10")
    assert resp.status_code == 200
    assert resp.json()["items"] == []


def test_invalid_page_returns_400():
    resp = requests.get(f"{BASE_URL}/api/products?page=0")
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_negative_per_page_returns_400():
    resp = requests.get(f"{BASE_URL}/api/products?per_page=-1")
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_per_page_clamped_to_50():
    resp = requests.get(f"{BASE_URL}/api/products?per_page=200")
    assert resp.status_code == 200
    assert resp.json()["per_page"] <= 50


def test_non_integer_page_returns_400():
    resp = requests.get(f"{BASE_URL}/api/products?page=abc")
    assert resp.status_code == 400
    assert "error" in resp.json()
