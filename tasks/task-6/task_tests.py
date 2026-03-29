import subprocess
import time
import signal
import requests
import pytest

BASE_URL = "http://127.0.0.1:5006"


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


def test_no_filters_returns_all_products():
    resp = requests.get(f"{BASE_URL}/api/products")
    assert resp.status_code == 200
    assert isinstance(resp.json(), list)
    assert len(resp.json()) >= 20


def test_search_by_name_substring_case_insensitive():
    resp = requests.get(f"{BASE_URL}/api/products?q=pro")
    assert resp.status_code == 200
    results = resp.json()
    for item in results:
        assert "pro" in item["name"].lower()


def test_filter_by_category():
    all_resp = requests.get(f"{BASE_URL}/api/products")
    categories = {p["category"] for p in all_resp.json()}
    cat = next(iter(categories))
    resp = requests.get(f"{BASE_URL}/api/products?category={cat}")
    assert resp.status_code == 200
    for item in resp.json():
        assert item["category"].lower() == cat.lower()


def test_filter_by_min_price():
    resp = requests.get(f"{BASE_URL}/api/products?min_price=50")
    assert resp.status_code == 200
    for item in resp.json():
        assert item["price"] >= 50


def test_filter_by_max_price():
    resp = requests.get(f"{BASE_URL}/api/products?max_price=30")
    assert resp.status_code == 200
    for item in resp.json():
        assert item["price"] <= 30


def test_combined_filters():
    resp = requests.get(f"{BASE_URL}/api/products?min_price=10&max_price=100&in_stock=true")
    assert resp.status_code == 200
    for item in resp.json():
        assert 10 <= item["price"] <= 100
        assert item["in_stock"] is True


def test_invalid_in_stock_value_returns_400():
    resp = requests.get(f"{BASE_URL}/api/products?in_stock=maybe")
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_invalid_price_filter_returns_400():
    resp = requests.get(f"{BASE_URL}/api/products?min_price=notanumber")
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_min_price_exceeds_max_price_returns_400():
    resp = requests.get(f"{BASE_URL}/api/products?min_price=100&max_price=10")
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_no_matches_returns_empty_list():
    resp = requests.get(f"{BASE_URL}/api/products?q=zzznonexistentproduct")
    assert resp.status_code == 200
    assert resp.json() == []
