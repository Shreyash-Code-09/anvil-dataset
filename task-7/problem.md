# Task: Implement a Webhook Receiver with HMAC Signature Verification

## Background
Third-party services send event notifications to your API via HTTP POST.
To prevent spoofed requests, each webhook is signed with an HMAC-SHA256 signature.

## Requirements

Implement `POST /api/webhook` that receives and verifies signed webhook payloads.

### Request Format
- **Body**: raw JSON bytes
- **Headers**:
  - `X-Signature`: hex-encoded HMAC-SHA256 of the raw request body, using a shared secret
  - `X-Event-Type`: a string identifying the event (e.g. `"order.created"`)

### Shared Secret
Store the secret in a module-level constant: `WEBHOOK_SECRET = "supersecretkey"`

### Behavior
1. If `X-Signature` header is missing, return **400** with `{"error": "Missing signature"}`
2. If `X-Event-Type` header is missing, return **400** with `{"error": "Missing event type"}`
3. Compute HMAC-SHA256 of the raw request body using `WEBHOOK_SECRET`.
   - If the computed signature does not match `X-Signature`, return **401**
     with `{"error": "Invalid signature"}`
   - Use **constant-time comparison** (`hmac.compare_digest`) to prevent timing attacks.
4. If the body is not valid JSON, return **400** with `{"error": "Invalid JSON body"}`
5. On success, append the event to a module-level list `received_events` as:
   ```python
   {"event_type": <X-Event-Type value>, "payload": <parsed JSON body>}
   ```
   Return **200** with `{"message": "Webhook received", "event_type": <event type>}`

### Notes
- Process headers before attempting to parse JSON.
- Signature verification must happen before JSON parsing.
