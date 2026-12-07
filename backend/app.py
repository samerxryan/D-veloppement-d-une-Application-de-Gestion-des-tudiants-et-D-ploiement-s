"""Student Management System - Tier 2 REST API (Flask + PostgreSQL).

This module exposes JSON endpoints only. It never renders server-side HTML,
so the frontend tier can be deployed independently (Nginx, VM, OpenStack
instance or Kubernetes pod).

Endpoints (see Agent/rest_api_specification.md):
    GET    /api/health
    GET    /api/students[?specialty=...]
    GET    /api/students/<id>
    POST   /api/students
    PUT    /api/students/<id>
    DELETE /api/students/<id>
    GET    /api/specialties
"""

import os
from datetime import datetime

import psycopg2
from dotenv import load_dotenv
from flask import Flask, jsonify, request
from flask_cors import CORS
from psycopg2 import errors

from db import DatabaseConfigError, get_cursor, get_db_config

# Load backend/.env before reading CORS_ORIGINS / FLASK_PORT below.
load_dotenv()

app = Flask(__name__)
# Keep accented French text readable in JSON responses instead of \uXXXX escapes.
app.json.ensure_ascii = False

# ---------------------------------------------------------------------------
# CORS: allowed origins are configured in .env (comma-separated).
# No host or IP is hardcoded in this file.
# ---------------------------------------------------------------------------
cors_origins = [
    origin.strip()
    for origin in os.getenv("CORS_ORIGINS", "").split(",")
    if origin.strip()
]
CORS(app, resources={r"/api/*": {"origins": cors_origins or "*"}})

# Warn at startup (without crashing) if the .env file is incomplete.
try:
    get_db_config()
except DatabaseConfigError as exc:
    app.logger.warning("Database configuration incomplete: %s", exc)

# ---------------------------------------------------------------------------
# SQL statements. User input is ALWAYS passed separately through %s
# placeholders (parameterized queries), never concatenated into the string.
# ---------------------------------------------------------------------------
SELECT_STUDENTS = """
    SELECT id, registration_number, last_name, first_name, specialty, created_at
    FROM students
    ORDER BY id DESC
"""
SELECT_STUDENTS_BY_SPECIALTY = """
    SELECT id, registration_number, last_name, first_name, specialty, created_at
    FROM students
    WHERE specialty = %s
    ORDER BY id DESC
"""
SELECT_STUDENT_BY_ID = """
    SELECT id, registration_number, last_name, first_name, specialty, created_at
    FROM students
    WHERE id = %s
"""
INSERT_STUDENT = """
    INSERT INTO students (registration_number, last_name, first_name, specialty)
    VALUES (%s, %s, %s, %s)
    RETURNING id, registration_number, last_name, first_name, specialty, created_at
"""
UPDATE_STUDENT = """
    UPDATE students
    SET registration_number = %s, last_name = %s, first_name = %s, specialty = %s
    WHERE id = %s
    RETURNING id, registration_number, last_name, first_name, specialty, created_at
"""
DELETE_STUDENT = "DELETE FROM students WHERE id = %s RETURNING id"
SELECT_SPECIALTIES = "SELECT DISTINCT specialty FROM students ORDER BY specialty ASC"

# Maximum length of each text column in the database schema.
FIELD_LIMITS = {
    "registration_number": 50,
    "last_name": 100,
    "first_name": 100,
    "specialty": 100,
}


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def validate_student_payload(payload):
    """Validate and normalize a student JSON body.

    Returns (cleaned_data, errors). ``cleaned_data`` is None when the payload
    is invalid. Every field is required, trimmed and length-limited.
    """
    if not isinstance(payload, dict):
        return None, ["Request body must be a JSON object."]

    cleaned = {}
    validation_errors = []

    for field, max_length in FIELD_LIMITS.items():
        value = payload.get(field)
        if not isinstance(value, str) or not value.strip():
            validation_errors.append("'" + field + "' is required.")
            continue

        value = value.strip()
        if len(value) > max_length:
            validation_errors.append(
                "'" + field + "' must be at most " + str(max_length) + " characters."
            )
            continue

        cleaned[field] = value

    if validation_errors:
        return None, validation_errors
    return cleaned, []


def serialize_student(row):
    """Convert a RealDictRow to JSON-safe data (datetime -> ISO 8601 string)."""
    student = dict(row)
    created_at = student.get("created_at")
    if isinstance(created_at, datetime):
        student["created_at"] = created_at.isoformat()
    return student


def json_error(message, status_code):
    """Consistent error envelope required by the API specification."""
    return jsonify({"error": message}), status_code


# ---------------------------------------------------------------------------
# Health check
# ---------------------------------------------------------------------------
@app.get("/api/health")
def health_check():
    """Confirm the API is up AND that PostgreSQL is reachable."""
    try:
        with get_cursor() as cursor:
            cursor.execute("SELECT 1")
        return jsonify({"status": "ok", "database": "connected"}), 200
    except Exception as exc:  # config error, connection error or psycopg2 error
        app.logger.warning("Health check failed: %s", exc)
        return jsonify({"status": "error", "database": "disconnected"}), 503


# ---------------------------------------------------------------------------
# Students - list / filter
# ---------------------------------------------------------------------------
@app.get("/api/students")
def list_students():
    """Return every student, optionally filtered by ?specialty=..."""
    specialty = (request.args.get("specialty") or "").strip()

    try:
        with get_cursor() as cursor:
            if specialty:
                cursor.execute(SELECT_STUDENTS_BY_SPECIALTY, (specialty,))
            else:
                cursor.execute(SELECT_STUDENTS)
            rows = cursor.fetchall()
        return jsonify([serialize_student(row) for row in rows]), 200
    except Exception as exc:
        app.logger.error("Failed to list students: %s", exc)
        return json_error("Database error while fetching students.", 500)


# ---------------------------------------------------------------------------
# Students - read one
# ---------------------------------------------------------------------------
@app.get("/api/students/<int:student_id>")
def get_student(student_id):
    try:
        with get_cursor() as cursor:
            cursor.execute(SELECT_STUDENT_BY_ID, (student_id,))
            row = cursor.fetchone()
    except Exception as exc:
        app.logger.error("Failed to fetch student %s: %s", student_id, exc)
        return json_error("Database error while fetching the student.", 500)

    if row is None:
        return json_error("Student not found", 404)
    return jsonify(serialize_student(row)), 200


# ---------------------------------------------------------------------------
# Students - create
# ---------------------------------------------------------------------------
@app.post("/api/students")
def create_student():
    data, validation_errors = validate_student_payload(request.get_json(silent=True))
    if validation_errors:
        return json_error(" ".join(validation_errors), 400)

    try:
        with get_cursor(commit=True) as cursor:
            cursor.execute(
                INSERT_STUDENT,
                (
                    data["registration_number"],
                    data["last_name"],
                    data["first_name"],
                    data["specialty"],
                ),
            )
            row = cursor.fetchone()
        return jsonify(serialize_student(row)), 201
    except errors.UniqueViolation:
        # UNIQUE constraint on registration_number was violated.
        return json_error("Registration number already exists", 409)
    except psycopg2.Error as exc:
        app.logger.error("Failed to create student: %s", exc)
        return json_error("Database error while creating the student.", 500)


# ---------------------------------------------------------------------------
# Students - update
# ---------------------------------------------------------------------------
@app.put("/api/students/<int:student_id>")
def update_student(student_id):
    data, validation_errors = validate_student_payload(request.get_json(silent=True))
    if validation_errors:
        return json_error(" ".join(validation_errors), 400)

    try:
        with get_cursor(commit=True) as cursor:
            cursor.execute(
                UPDATE_STUDENT,
                (
                    data["registration_number"],
                    data["last_name"],
                    data["first_name"],
                    data["specialty"],
                    student_id,
                ),
            )
            row = cursor.fetchone()
    except errors.UniqueViolation:
        return json_error("Registration number already exists", 409)
    except psycopg2.Error as exc:
        app.logger.error("Failed to update student %s: %s", student_id, exc)
        return json_error("Database error while updating the student.", 500)

    if row is None:
        return json_error("Student not found", 404)
    return jsonify(serialize_student(row)), 200


# ---------------------------------------------------------------------------
# Students - delete
# ---------------------------------------------------------------------------
@app.delete("/api/students/<int:student_id>")
def delete_student(student_id):
    try:
        with get_cursor(commit=True) as cursor:
            cursor.execute(DELETE_STUDENT, (student_id,))
            deleted = cursor.fetchone()
    except psycopg2.Error as exc:
        app.logger.error("Failed to delete student %s: %s", student_id, exc)
        return json_error("Database error while deleting the student.", 500)

    if deleted is None:
        return json_error("Student not found", 404)
    return jsonify({"message": "Student deleted successfully"}), 200


# ---------------------------------------------------------------------------
# Distinct specialties (used to build the frontend filter dynamically)
# ---------------------------------------------------------------------------
@app.get("/api/specialties")
def list_specialties():
    try:
        with get_cursor() as cursor:
            cursor.execute(SELECT_SPECIALTIES)
            rows = cursor.fetchall()
        return jsonify([row["specialty"] for row in rows]), 200
    except Exception as exc:
        app.logger.error("Failed to list specialties: %s", exc)
        return json_error("Database error while fetching specialties.", 500)


# ---------------------------------------------------------------------------
# JSON error handlers (the API never returns HTML pages)
# ---------------------------------------------------------------------------
@app.errorhandler(404)
def handle_not_found(_error):
    return json_error("Resource not found", 404)


@app.errorhandler(405)
def handle_method_not_allowed(_error):
    return json_error("Method not allowed", 405)


@app.errorhandler(500)
def handle_internal_error(_error):
    return json_error("Internal server error", 500)


# ---------------------------------------------------------------------------
# Entry point (local development). In production use Gunicorn:
#   gunicorn --bind 0.0.0.0:5000 app:app
# ---------------------------------------------------------------------------
if __name__ == "__main__":
    port = int(os.getenv("FLASK_PORT", "5000"))
    debug = os.getenv("FLASK_DEBUG", "false").lower() in {"1", "true", "yes"}
    # 0.0.0.0 makes the API reachable from other VMs / Kubernetes pods.
    app.run(host="0.0.0.0", port=port, debug=debug)
