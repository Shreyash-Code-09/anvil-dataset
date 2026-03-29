# Task: Implement Product Search and Filter Endpoint

## Background
The API has a `GET /api/products` route that returns all products. Each product has the fields:
`id` (int), `name` (str), `category` (str), `price` (float), `in_stock` (bool).

The product list is pre-seeded at startup with at least 20 products spanning multiple categories.

## Requirements

Add query-parameter-based **search and filtering** to `GET /api/products`.

### Query Parameters

| Parameter   | Type   | Description                                              |
|-------------|--------|----------------------------------------------------------|
| `q`         | str    | Case-insensitive substring search on `name`              |
| `category`  | str    | Exact match on `category` (case-insensitive)             |
| `min_price` | float  | Include only products with `price >= min_price`          |
| `max_price` | float  | Include only products with `price <= max_price`          |
| `in_stock`  | bool   | `true` = only in-stock; `false` = only out-of-stock      |

### Behavior
1. All parameters are optional; omitting a parameter means no filtering on that field.
2. Multiple filters combine with AND logic (all conditions must match).
3. `in_stock` accepts the strings `"true"` and `"false"` (case-insensitive).
   If any other value is provided, return **400** with `{"error": "Invalid value for in_stock"}`.
4. If `min_price` or `max_price` cannot be parsed as floats, return **400** with
   `{"error": "Invalid price filter"}`.
5. If `min_price > max_price` (both provided), return **400** with
   `{"error": "min_price cannot exceed max_price"}`.
6. Return **200** with a JSON array of matching products (may be empty).

### Notes
- Do not paginate results in this task.
- Preserve the original product list; filtering must not mutate it.
