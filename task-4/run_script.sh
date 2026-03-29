#!/bin/bash
set -e
cd /app
mkdir -p tasks/task-4
cat > tasks/task-4/task_tests.py << 'ANVIL_TEST_CODE'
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
ANVIL_TEST_CODE
cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify

app = Flask(__name__)
products = [{"id": i, "name": f"Product {i}", "price": float(i * 5)} for i in range(1, 26)]

@app.route("/api/products", methods=["GET"])
def get_products():
    try:
        page = int(request.args.get("page", 1))
        per_page = int(request.args.get("per_page", 10))
    except ValueError:
        return jsonify({"error": "Invalid pagination parameters"}), 400
    if page < 1:
        return jsonify({"error": "page must be >= 1"}), 400
    if per_page < 1:
        return jsonify({"error": "per_page must be >= 1"}), 400
    per_page = min(per_page, 50)
    total = len(products)
    start = (page - 1) * per_page
    items = products[start:start + per_page]
    return jsonify({"page": page, "per_page": per_page, "total": total, "items": items}), 200

if __name__ == "__main__":
    app.run(port=5004)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-4/task_tests.py 2>&1 || true
