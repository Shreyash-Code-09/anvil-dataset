#!/bin/bash
set -e
cd /app
mkdir -p tasks/task-10
cat > tasks/task-10/task_tests.py << 'ANVIL_TEST_CODE'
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
ANVIL_TEST_CODE
cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify
import re

app = Flask(__name__)
inventory = {}

@app.route("/api/inventory/bulk", methods=["POST"])
def bulk_import():
    data = request.get_json() or {}
    if "items" not in data or not isinstance(data["items"], list):
        return jsonify({"error": "items must be a list"}), 400
    if len(data["items"]) == 0:
        return jsonify({"error": "items list is empty"}), 400
    if len(data["items"]) > 100:
        return jsonify({"error": "Too many items (max 100)"}), 400
    results = []
    imported = 0
    failed = 0
    for item in data["items"]:
        sku = item.get("sku")
        if not sku or not re.match(r"^[A-Za-z0-9]{3,20}$", str(sku)):
            results.append({"sku": sku, "status": "error", "error": "Invalid SKU"})
            failed += 1
            continue
        if not item.get("name") or not isinstance(item["name"], str):
            results.append({"sku": sku, "status": "error", "error": "Invalid name"})
            failed += 1
            continue
        if not isinstance(item.get("quantity"), int) or item["quantity"] < 0:
            results.append({"sku": sku, "status": "error", "error": "Invalid quantity"})
            failed += 1
            continue
        if not isinstance(item.get("price"), (int, float)) or item["price"] <= 0:
            results.append({"sku": sku, "status": "error", "error": "Invalid price"})
            failed += 1
            continue
        inventory[sku] = {"sku": sku, "name": item["name"], "quantity": item["quantity"], "price": item["price"]}
        results.append({"sku": sku, "status": "ok"})
        imported += 1
    return jsonify({"imported": imported, "failed": failed, "results": results}), 207

if __name__ == "__main__":
    app.run(port=5010)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-10/task_tests.py 2>&1 || true
