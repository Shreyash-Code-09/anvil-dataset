#!/bin/bash
set -e
cd /app
mkdir -p tasks/task-6
cat > tasks/task-6/task_tests.py << 'ANVIL_TEST_CODE'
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
ANVIL_TEST_CODE
cat > /app/app.py << 'ANVIL_APP_CODE'
from flask import Flask, request, jsonify

app = Flask(__name__)
products = [
    {"id": 1,  "name": "Pro Headphones",  "category": "electronics", "price": 79.99,  "in_stock": True},
    {"id": 2,  "name": "Wireless Mouse",  "category": "electronics", "price": 29.99,  "in_stock": True},
    {"id": 3,  "name": "Desk Lamp",       "category": "furniture",   "price": 45.00,  "in_stock": False},
    {"id": 4,  "name": "Notebook",        "category": "stationery",  "price": 5.99,   "in_stock": True},
    {"id": 5,  "name": "Pro Keyboard",    "category": "electronics", "price": 120.00, "in_stock": True},
    {"id": 6,  "name": "Office Chair",    "category": "furniture",   "price": 250.00, "in_stock": True},
    {"id": 7,  "name": "Pen Set",         "category": "stationery",  "price": 8.99,   "in_stock": True},
    {"id": 8,  "name": "Monitor",         "category": "electronics", "price": 399.99, "in_stock": False},
    {"id": 9,  "name": "Bookshelf",       "category": "furniture",   "price": 89.99,  "in_stock": True},
    {"id": 10, "name": "Stapler",         "category": "stationery",  "price": 12.50,  "in_stock": True},
    {"id": 11, "name": "Webcam Pro",      "category": "electronics", "price": 65.00,  "in_stock": True},
    {"id": 12, "name": "Standing Desk",   "category": "furniture",   "price": 499.00, "in_stock": False},
    {"id": 13, "name": "Highlighters",    "category": "stationery",  "price": 4.99,   "in_stock": True},
    {"id": 14, "name": "USB Hub",         "category": "electronics", "price": 35.00,  "in_stock": True},
    {"id": 15, "name": "Filing Cabinet",  "category": "furniture",   "price": 175.00, "in_stock": True},
    {"id": 16, "name": "Sticky Notes",    "category": "stationery",  "price": 3.49,   "in_stock": True},
    {"id": 17, "name": "Laptop Stand",    "category": "electronics", "price": 55.00,  "in_stock": True},
    {"id": 18, "name": "Bookends",        "category": "furniture",   "price": 22.00,  "in_stock": False},
    {"id": 19, "name": "Whiteboard",      "category": "stationery",  "price": 39.99,  "in_stock": True},
    {"id": 20, "name": "Pro Webcam",      "category": "electronics", "price": 95.00,  "in_stock": True},
]

@app.route("/api/products", methods=["GET"])
def get_products():
    q = request.args.get("q")
    category = request.args.get("category")
    min_price = request.args.get("min_price")
    max_price = request.args.get("max_price")
    in_stock = request.args.get("in_stock")
    if in_stock is not None:
        if in_stock.lower() not in ("true", "false"):
            return jsonify({"error": "Invalid value for in_stock"}), 400
        in_stock = in_stock.lower() == "true"
    if min_price is not None:
        try:
            min_price = float(min_price)
        except ValueError:
            return jsonify({"error": "Invalid price filter"}), 400
    if max_price is not None:
        try:
            max_price = float(max_price)
        except ValueError:
            return jsonify({"error": "Invalid price filter"}), 400
    if min_price is not None and max_price is not None and min_price > max_price:
        return jsonify({"error": "min_price cannot exceed max_price"}), 400
    result = list(products)
    if q:
        result = [p for p in result if q.lower() in p["name"].lower()]
    if category:
        result = [p for p in result if p["category"].lower() == category.lower()]
    if min_price is not None:
        result = [p for p in result if p["price"] >= min_price]
    if max_price is not None:
        result = [p for p in result if p["price"] <= max_price]
    if in_stock is not None:
        result = [p for p in result if p["in_stock"] == in_stock]
    return jsonify(result), 200

if __name__ == "__main__":
    app.run(port=5006)
ANVIL_APP_CODE

python3 -m pytest -v tasks/task-6/task_tests.py 2>&1 || true
