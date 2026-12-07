"""PostgreSQL connection helpers for the Student Management System API.

All credentials come from backend/.env (loaded by python-dotenv). Nothing is
hardcoded here, so the same code runs on Windows, VMs, OpenStack and Kubernetes.
"""

import os
from contextlib import contextmanager

import psycopg2
from dotenv import load_dotenv
from psycopg2.extras import RealDictCursor

# Load backend/.env once when this module is imported.
load_dotenv()

REQUIRED_ENV_VARS = ("DB_HOST", "DB_PORT", "DB_NAME", "DB_USER", "DB_PASSWORD")


class DatabaseConfigError(RuntimeError):
    """Raised when the .env file is missing or contains invalid DB settings."""


class DatabaseConnectionError(RuntimeError):
    """Raised when PostgreSQL cannot be reached."""


def get_db_config():
    """Build the psycopg2 connection arguments from environment variables.

    Fails fast with an explicit message instead of silently using defaults,
    which prevents accidentally connecting to the wrong database in production.
    """
    missing = [name for name in REQUIRED_ENV_VARS if not os.getenv(name, "").strip()]
    if missing:
        raise DatabaseConfigError(
            "Missing required environment variables: "
            + ", ".join(missing)
            + ". Copy backend/.env.example to backend/.env and fill in the values."
        )

    try:
        port = int(os.environ["DB_PORT"])
    except ValueError as exc:
        raise DatabaseConfigError("DB_PORT must be an integer (for example 5432).") from exc

    return {
        "host": os.environ["DB_HOST"].strip(),
        "port": port,
        "dbname": os.environ["DB_NAME"].strip(),
        "user": os.environ["DB_USER"].strip(),
        "password": os.environ["DB_PASSWORD"],
        # Stop waiting after 5 seconds so API requests fail quickly instead of hanging.
        "connect_timeout": 5,
        # Return rows as dictionaries ({"column": value}) instead of tuples.
        "cursor_factory": RealDictCursor,
    }


def get_connection():
    """Open a new PostgreSQL connection or raise a clear error."""
    try:
        return psycopg2.connect(**get_db_config())
    except psycopg2.OperationalError as exc:
        raise DatabaseConnectionError(
            "Could not connect to PostgreSQL. Check DB_HOST/DB_PORT/DB_NAME/DB_USER/DB_PASSWORD in backend/.env."
        ) from exc


@contextmanager
def get_cursor(commit=False):
    """Provide a cursor, commit on success, roll back on error, always close.

    Usage:
        with get_cursor() as cursor:              # read-only query
            cursor.execute("SELECT 1")

        with get_cursor(commit=True) as cursor:   # INSERT / UPDATE / DELETE
            cursor.execute("INSERT ...", (value,))
    """
    connection = None
    try:
        connection = get_connection()
        with connection.cursor() as cursor:
            yield cursor
        if commit:
            connection.commit()
    except Exception:
        # Roll back any partial transaction before letting the error bubble up.
        if connection is not None:
            connection.rollback()
        raise
    finally:
        # Always release the connection back to PostgreSQL.
        if connection is not None:
            connection.close()
