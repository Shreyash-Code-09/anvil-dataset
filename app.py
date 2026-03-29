from flask import Flask, request, jsonify

app = Flask(__name__)
users = {}

@app.route("/api/register", methods=["POST"])
def register():
    data = request.get_json() or {}
    if not all(k in data for k in ("username", "email", "password")):
        return jsonify({"error": "Missing required fields"}), 400
    if data["email"].count("@") != 1:
        return jsonify({"error": "Invalid email format"}), 400
    if len(data["password"]) < 8:
        return jsonify({"error": "Password too short"}), 400
    if data["username"] in users:
        return jsonify({"error": "Username already exists"}), 409
    users[data["username"]] = {
        "email": data["email"],
        "password": data["password"]
    }
    return jsonify({"message": "User registered", "username": data["username"]}), 201

if __name__ == "__main__":
    app.run(port=5001)