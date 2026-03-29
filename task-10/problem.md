# Task: Implement Bulk Item Import Endpoint

## Background
The Flask API manages an inventory system. Items are stored in a module-level dict `inventory`
keyed by item `sku` (string). Each item has:
- `sku` (str) — unique identifier, 3–20 alphanumeric characters
- `name` (str) — non-empty
- `quantity` (int) — must be >= 0
- `price` (float) — must be > 0

## Requirements

Implement `POST /api/inventory/bulk` that imports multiple items in one request.

### Request Body (JSON)
```json
{
  "items": [
    {"sku": "ABC123", "name": "Widget", "quantity": 10, "price": 4.99},
    {"sku": "DEF456", "name": "Gadget", "quantity": 0,  "price": 12.50}
  ]
}
```

### Behavior
1. If the top-level `items` key is missing or not a list, return **400**
   with `{"error": "items must be a list"}`
2. If `items` is an empty list, return **400** with `{"error": "items list is empty"}`
3. If `items` contains more than **100** entries, return **400**
   with `{"error": "Too many items (max 100)"}`
4. Validate each item independently. For each item, check:
   - `sku` is present and matches `^[A-Za-z0-9]{3,20}$` — if invalid:
     `{"sku": <value or null>, "error": "Invalid SKU"}`
   - `name` is a non-empty string — if invalid:
     `{"sku": <sku>, "error": "Invalid name"}`
   - `quantity` is an integer >= 0 — if invalid:
     `{"sku": <sku>, "error": "Invalid quantity"}`
   - `price` is a number > 0 — if invalid:
     `{"sku": <sku>, "error": "Invalid price"}`
5. Process all items. Items that pass validation are upserted into `inventory`
   (insert if new SKU, overwrite if existing).
6. Return **207 Multi-Status** with:
```json
{
  "imported": 2,
  "failed": 1,
  "results": [
    {"sku": "ABC123", "status": "ok"},
    {"sku": "DEF456", "status": "ok"},
    {"sku": null,     "status": "error", "error": "Invalid SKU"}
  ]
}
```

### Notes
- Do NOT short-circuit on the first error — process all items in the list.
- If a SKU already exists in inventory, overwrite it with the new values.
- The `imported` count reflects only successfully processed items.
