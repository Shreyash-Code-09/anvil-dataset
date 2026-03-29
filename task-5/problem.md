# Task: Implement a Per-IP Rate Limiter Middleware

## Background
The Flask application has multiple endpoints. You need to add a rate-limiting decorator
that can be applied to individual routes.

## Requirements

Implement a `rate_limit(max_calls, period_seconds)` decorator factory that limits how many
times a given IP address can call the decorated endpoint within a rolling time window.

### Parameters
- `max_calls` — maximum number of allowed calls per IP within the time window
- `period_seconds` — the length of the rolling time window in seconds

### Behavior
1. Track calls per IP using a module-level dict (no external libraries like Redis).
2. Each IP has an independent counter and window.
3. When an IP's call count within `period_seconds` exceeds `max_calls`, return HTTP **429**
   with JSON: `{"error": "Rate limit exceeded"}`
4. After the window expires, the counter resets and the IP can call again.
5. The decorator must preserve the wrapped function's name and docstring (`functools.wraps`).

### Example Usage
```python
@app.route("/api/ping")
@rate_limit(max_calls=3, period_seconds=60)
def ping():
    return jsonify({"message": "pong"}), 200
```

### Apply the decorator to:
- `GET /api/ping` — rate limit: **3 calls per 10 seconds**
- `GET /api/status` — rate limit: **5 calls per 10 seconds**

Both endpoints should return HTTP **200** with `{"message": "pong"}` and `{"message": "ok"}` respectively when not rate-limited.
