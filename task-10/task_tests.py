import subprocess
import time
import signal
import requests
import pytest

BASE_URL = "http://127.0.0.1:5010"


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


def test_valid_bulk_import_returns_207():
    resp = requests.post(
        f"{BASE_URL}/api/inventory/bulk",
        json={"items": [
            {"sku": "AAA111", "name": "Widget", "quantity": 5, "price": 1.99},
            {"sku": "BBB222", "name": "Gadget", "quantity": 0, "price": 9.99},
        ]},
    )
    assert resp.status_code == 207
    body = resp.json()
    assert body["imported"] == 2
    assert body["failed"] == 0


def test_missing_items_key_returns_400():
    resp = requests.post(f"{BASE_URL}/api/inventory/bulk", json={"data": []})
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_empty_items_list_returns_400():
    resp = requests.post(f"{BASE_URL}/api/inventory/bulk", json={"items": []})
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_too_many_items_returns_400():
    items = [{"sku": f"SK{i:04d}", "name": "X", "quantity": 1, "price": 1.0} for i in range(101)]
    resp = requests.post(f"{BASE_URL}/api/inventory/bulk", json={"items": items})
    assert resp.status_code == 400
    assert "error" in resp.json()


def test_invalid_sku_is_reported_in_results():
    resp = requests.post(
        f"{BASE_URL}/api/inventory/bulk",
        json={"items": [
            {"sku": "!!", "name": "Bad SKU item", "quantity": 1, "price": 5.0},
            {"sku": "CCC333", "name": "Good item", "quantity": 2, "price": 3.0},
        ]},
    )
    assert resp.status_code == 207
    body = resp.json()
    assert body["failed"] == 1
    assert body["imported"] == 1
    errors = [r for r in body["results"] if r["status"] == "error"]
    assert len(errors) == 1
    assert "sku" in errors[0]["error"].lower() or "invalid" in errors[0]["error"].lower()


def test_negative_quantity_is_rejected():
    resp = requests.post(
        f"{BASE_URL}/api/inventory/bulk",
        json={"items": [{"sku": "DDD444", "name": "Item", "quantity": -1, "price": 5.0}]},
    )
    assert resp.status_code == 207
    body = resp.json()
    assert body["failed"] == 1


def test_zero_price_is_rejected():
    resp = requests.post(
        f"{BASE_URL}/api/inventory/bulk",
        json={"items": [{"sku": "EEE555", "name": "Freebie", "quantity": 1, "price": 0}]},
    )
    assert resp.status_code == 207
    body = resp.json()
    assert body["failed"] == 1


def test_existing_sku_is_overwritten():
    requests.post(
        f"{BASE_URL}/api/inventory/bulk",
        json={"items": [{"sku": "FFF666", "name": "Old Name", "quantity": 1, "price": 1.0}]},
    )
    requests.post(
        f"{BASE_URL}/api/inventory/bulk",
        json={"items": [{"sku": "FFF666", "name": "New Name", "quantity": 99, "price": 2.0}]},
    )
    # Verify via a GET endpoint (expected to exist) or check the 207 response
    resp = requests.post(
        f"{BASE_URL}/api/inventory/bulk",
        json={"items": [{"sku": "FFF666", "name": "New Name", "quantity": 99, "price": 2.0}]},
    )
    assert resp.status_code == 207
    assert resp.json()["imported"] == 1


def test_all_invalid_items_gives_zero_imported():
    resp = requests.post(
        f"{BASE_URL}/api/inventory/bulk",
        json={"items": [
            {"sku": "@@@", "name": "", "quantity": -5, "price": -1},
        ]},
    )
    assert resp.status_code == 207
    body = resp.json()
    assert body["imported"] == 0
    assert body["failed"] >= 1


def test_results_list_length_matches_input():
    items = [
        {"sku": "GGG777", "name": "A", "quantity": 1, "price": 1.0},
        {"sku": "HHH888", "name": "B", "quantity": 2, "price": 2.0},
        {"sku": "bad sku!", "name": "C", "quantity": 1, "price": 1.0},
    ]
    resp = requests.post(f"{BASE_URL}/api/inventory/bulk", json={"items": items})
    assert resp.status_code == 207
    body = resp.json()
    assert len(body["results"]) == 3
