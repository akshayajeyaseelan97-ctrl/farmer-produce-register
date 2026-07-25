"""
app.py
Flask backend for the Farmer Producer Group Produce Collection
and Payment Register.

Every field is validated and every derived figure (amount) is
calculated here on the server, never trusted from the client,
so every user of the register sees the same number.
"""
from datetime import date
from flask import Flask, jsonify, request, send_from_directory
import sqlite3
import os

from database import get_connection, init_db, DB_PATH

app = Flask(__name__, static_folder=None)
FRONTEND_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "frontend")


# ------------------------------------------------------------------
# Static frontend
# ------------------------------------------------------------------
@app.route("/")
def serve_index():
    return send_from_directory(FRONTEND_DIR, "index.html")


@app.route("/<path:filename>")
def serve_static(filename):
    return send_from_directory(FRONTEND_DIR, filename)


# ------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------
def error(message, status=400):
    return jsonify({"error": message}), status


def row_to_dict(row):
    return dict(row) if row else None


# ------------------------------------------------------------------
# Reference data
# ------------------------------------------------------------------
@app.route("/api/members", methods=["GET"])
def list_members():
    conn = get_connection()
    rows = conn.execute(
        "SELECT member_id, name, phone, village, is_active FROM members ORDER BY name"
    ).fetchall()
    conn.close()
    return jsonify([row_to_dict(r) for r in rows])


@app.route("/api/produce-types", methods=["GET"])
def list_produce_types():
    conn = get_connection()
    rows = conn.execute(
        "SELECT produce_type_id, name, unit, default_rate FROM produce_types ORDER BY name"
    ).fetchall()
    conn.close()
    return jsonify([row_to_dict(r) for r in rows])


# ------------------------------------------------------------------
# Task 1: create a collection record (server-side validation +
# server-side calculation of the derived "amount" figure)
# ------------------------------------------------------------------
@app.route("/api/collections", methods=["POST"])
def create_collection():
    data = request.get_json(silent=True) or {}

    member_id = data.get("member_id")
    produce_type_id = data.get("produce_type_id")
    quantity = data.get("quantity")
    rate = data.get("rate")
    collection_date = data.get("collection_date")
    notes = data.get("notes") or None

    # ---- Presence checks ----
    missing = [
        field
        for field, value in [
            ("member_id", member_id),
            ("produce_type_id", produce_type_id),
            ("quantity", quantity),
            ("rate", rate),
            ("collection_date", collection_date),
        ]
        if value in (None, "")
    ]
    if missing:
        return error(f"Missing required field(s): {', '.join(missing)}")

    # ---- Type / value checks ----
    try:
        member_id = int(member_id)
        produce_type_id = int(produce_type_id)
        quantity = float(quantity)
        rate = float(rate)
    except (ValueError, TypeError):
        return error("member_id, produce_type_id, quantity and rate must be numbers")

    if quantity <= 0:
        return error("Quantity must be greater than zero")
    if rate <= 0:
        return error("Rate must be greater than zero")

    try:
        parsed_date = date.fromisoformat(collection_date)
    except ValueError:
        return error("collection_date must be in YYYY-MM-DD format")
    if parsed_date > date.today():
        return error("collection_date cannot be in the future")

    conn = get_connection()

    member = conn.execute(
        "SELECT member_id FROM members WHERE member_id = ?", (member_id,)
    ).fetchone()
    if not member:
        conn.close()
        return error(f"No member exists with id {member_id}", 404)

    produce = conn.execute(
        "SELECT produce_type_id FROM produce_types WHERE produce_type_id = ?",
        (produce_type_id,),
    ).fetchone()
    if not produce:
        conn.close()
        return error(f"No produce type exists with id {produce_type_id}", 404)

    # ---- Derived figure, calculated on the server ----
    amount = round(quantity * rate, 2)

    try:
        cur = conn.execute(
            """INSERT INTO collections
               (member_id, produce_type_id, quantity, rate, amount, collection_date, notes)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            (member_id, produce_type_id, quantity, rate, amount, collection_date, notes),
        )
        collection_id = cur.lastrowid
        conn.execute(
            "INSERT INTO payment_status_history (collection_id, status) VALUES (?, 'pending')",
            (collection_id,),
        )
        conn.commit()
    except sqlite3.IntegrityError as e:
        conn.close()
        msg = str(e)
        if "UNIQUE" in msg:
            return error(
                "A collection record for this member, produce type and date already exists"
            )
        return error(f"Could not save record: {msg}")

    row = conn.execute(
        "SELECT * FROM v_collections_current WHERE collection_id = ?", (collection_id,)
    ).fetchone()
    conn.close()
    return jsonify(row_to_dict(row)), 201


# ------------------------------------------------------------------
# Task 2: listing with search, filter and "needs attention" ordering
# ------------------------------------------------------------------
@app.route("/api/collections", methods=["GET"])
def list_collections():
    q = request.args.get("q", "").strip()
    status = request.args.get("status", "").strip()

    sql = "SELECT * FROM v_collections_current WHERE 1=1"
    params = []

    if q:
        sql += " AND (member_name LIKE ? OR produce_name LIKE ?)"
        like = f"%{q}%"
        params.extend([like, like])

    if status in ("pending", "paid"):
        sql += " AND status = ?"
        params.append(status)

    # Needs-attention ordering: pending payments first (that is the
    # secretary's real question - "who is still owed money?"), then
    # the oldest unpaid slips first, newest records last within a group.
    sql += """
        ORDER BY
            CASE status WHEN 'pending' THEN 0 ELSE 1 END,
            collection_date ASC
    """

    conn = get_connection()
    rows = conn.execute(sql, params).fetchall()
    conn.close()
    return jsonify({"count": len(rows), "results": [row_to_dict(r) for r in rows]})


@app.route("/api/collections/<int:collection_id>", methods=["GET"])
def get_collection(collection_id):
    conn = get_connection()
    row = conn.execute(
        "SELECT * FROM v_collections_current WHERE collection_id = ?", (collection_id,)
    ).fetchone()
    conn.close()
    if not row:
        return error("Collection record not found", 404)
    return jsonify(row_to_dict(row))


# ------------------------------------------------------------------
# Mark a collection as paid (adds a new history row, never
# overwrites the previous one)
# ------------------------------------------------------------------
@app.route("/api/collections/<int:collection_id>/mark-paid", methods=["POST"])
def mark_paid(collection_id):
    conn = get_connection()
    row = conn.execute(
        "SELECT collection_id FROM collections WHERE collection_id = ?", (collection_id,)
    ).fetchone()
    if not row:
        conn.close()
        return error("Collection record not found", 404)

    conn.execute(
        "INSERT INTO payment_status_history (collection_id, status, changed_by) "
        "VALUES (?, 'paid', 'secretary')",
        (collection_id,),
    )
    conn.commit()
    updated = conn.execute(
        "SELECT * FROM v_collections_current WHERE collection_id = ?", (collection_id,)
    ).fetchone()
    conn.close()
    return jsonify(row_to_dict(updated))


# ------------------------------------------------------------------
# Health check (used to confirm the API is reachable / not silent)
# ------------------------------------------------------------------
@app.route("/api/health", methods=["GET"])
def health():
    return jsonify({"status": "ok", "db_exists": os.path.exists(DB_PATH)})


if __name__ == "__main__":
    if not os.path.exists(DB_PATH):
        print("No database found - initialising with seed data...")
        init_db(seed=True)
    app.run(debug=True, port=5000)
