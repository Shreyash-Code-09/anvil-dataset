# Task: Implement PATCH Endpoint for Partial User Profile Updates

## Background
The application stores user profiles in a module-level dict `profiles` keyed by integer user ID.
Each profile has the following fields:
- `id` (int) — immutable
- `display_name` (str)
- `bio` (str, max 300 chars)
- `website` (str, must start with `https://` if provided)
- `is_public` (bool)

Profiles are pre-seeded at startup with at least 3 sample profiles.

## Requirements

Implement `PATCH /api/profiles/<int:user_id>` for **partial** profile updates.

### Behavior
1. If `user_id` does not exist, return **404** with `{"error": "Profile not found"}`
2. Only update fields that are **present** in the request JSON body.
   - Fields not in the body must remain unchanged.
3. The `id` field must never be updated. If the body contains `id`, return **400**
   with `{"error": "Cannot update id field"}`
4. Validate `bio`: if longer than 300 characters, return **400**
   with `{"error": "Bio exceeds 300 characters"}`
5. Validate `website`: if provided and not starting with `https://`, return **400**
   with `{"error": "Website must start with https://"}`
6. Validate `is_public`: must be a boolean. If a non-boolean type is given (e.g., string `"true"`),
   return **400** with `{"error": "is_public must be a boolean"}`
7. On success, return **200** with the full updated profile object.

### Notes
- Validations must run **before** mutating the stored profile.
- An empty body `{}` is valid and returns the profile unchanged.
