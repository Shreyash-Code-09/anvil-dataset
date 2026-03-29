# Task: Implement API Key Authentication Middleware

## Background
The Flask API needs to protect certain routes using API key authentication.
API keys are stored in a module-level dict:

```python
API_KEYS = {
    "key-alpha-001": {"user": "alice", "role": "admin"},
    "key-beta-002":  {"user": "bob",   "role": "viewer"},
    "key-gamma-003": {"user": "carol", "role": "editor"},
}
```

## Requirements

Implement a `require_api_key` decorator that protects routes.

### How API Keys Are Passed
Clients send the key in the `Authorization` header as:
```
Authorization: Bearer <api-key>
```

### Behavior
1. If the `Authorization` header is absent, return **401** with
   `{"error": "Authorization header required"}`
2. If the header is present but does not start with `"Bearer "` (note the space),
   return **401** with `{"error": "Invalid authorization format"}`
3. Extract the key after `"Bearer "`. If the key is not in `API_KEYS`, return **403**
   with `{"error": "Invalid API key"}`
4. If the key is valid, inject the key metadata into the request context so the route
   can access it via `g.current_user` (a dict with `user` and `role`).
5. Use `functools.wraps` to preserve the wrapped function's name.

### Apply the decorator to:
- `GET /api/admin/stats` — protected; returns `{"stats": "some data", "user": g.current_user["user"]}`
- `GET /api/me` — protected; returns `{"user": g.current_user["user"], "role": g.current_user["role"]}`

### Notes
- Unauthenticated access to protected routes must always return 401 or 403, never 200.
- The decorator must work for any route it is applied to.
