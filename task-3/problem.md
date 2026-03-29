# Task: Implement Notes CRUD Endpoints

## Background
You are extending a Flask REST API. A module-level dict `notes` stores notes by integer ID.
A module-level counter `next_id` starts at 1 and increments with each new note.

## Requirements

Implement the following four endpoints:

---

### 1. Create Note — `POST /api/notes`

**Request body:**
```json
{"title": "My Note", "content": "Some text here"}
```

**Behavior:**
- If `title` is missing or empty string, return **400** with `{"error": "Title is required"}`
- On success, store the note with an auto-incremented integer `id`, return **201**:
  ```json
  {"id": 1, "title": "My Note", "content": "Some text here"}
  ```
- `content` is optional; default to empty string `""` if absent.

---

### 2. List Notes — `GET /api/notes`

**Behavior:**
- Return **200** with a JSON array of all notes (may be empty):
  ```json
  [{"id": 1, "title": "My Note", "content": "Some text here"}]
  ```

---

### 3. Get Note — `GET /api/notes/<int:note_id>`

**Behavior:**
- If the note does not exist, return **404** with `{"error": "Note not found"}`
- Otherwise return **200** with the note object.

---

### 4. Delete Note — `DELETE /api/notes/<int:note_id>`

**Behavior:**
- If the note does not exist, return **404** with `{"error": "Note not found"}`
- Otherwise delete it and return **200** with `{"message": "Note deleted"}`

---

### Notes
- IDs must be positive integers assigned sequentially starting from 1.
- Deleted note IDs must not be reused.
