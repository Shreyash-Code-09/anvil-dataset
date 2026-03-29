# Task: Add Pagination to the Products List Endpoint

## Background
The Flask API has a `GET /api/products` endpoint that currently returns all products in the
module-level list `products` (each product is a dict with keys `id`, `name`, `price`).
The list is pre-seeded with 25 products at startup.

## Requirements

Modify `GET /api/products` to support **query-parameter-based pagination**.

### Query Parameters
| Parameter | Type | Default | Description                    |
|-----------|------|---------|--------------------------------|
| `page`    | int  | 1       | Page number (1-indexed)        |
| `per_page`| int  | 10      | Number of items per page (max 50) |

### Response Format (HTTP 200)
```json
{
  "page": 1,
  "per_page": 10,
  "total": 25,
  "items": [ ... ]
}
```

### Validation Rules
1. If `page` is less than 1, return **400** with `{"error": "page must be >= 1"}`
2. If `per_page` is less than 1, return **400** with `{"error": "per_page must be >= 1"}`
3. If `per_page` exceeds 50, clamp it to 50 (do NOT return an error).
4. If `page` is beyond the last page, return **200** with an empty `items` list.
5. If `page` or `per_page` are not valid integers, return **400** with `{"error": "Invalid pagination parameters"}`

### Notes
- `total` must always reflect the total number of products regardless of pagination.
- The order of items in each page must be consistent (preserve original list order).
