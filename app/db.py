# TRAINING SEED - deliberately insecure, do not copy
# Seed S3: search_notes() builds its SQL with an f-string from a query parameter (SQL injection).
# It imitates a flaw an AI coding agent wrote and nobody reviewed. Every other function here uses
# parameterized queries on purpose, so the one bad function stands out to CodeQL and to a custom
# Opengrep rule. Fixing it is part of the labs; do not copy this pattern into real code.
"""SQLite storage for notes-api (standard library sqlite3 only)."""

import os
import sqlite3
from contextlib import closing

DEFAULT_DB_PATH = "notes.db"


def db_path() -> str:
    """Path of the SQLite file. Set NOTES_DB to change it (the tests use a temporary file)."""
    return os.environ.get("NOTES_DB", DEFAULT_DB_PATH)


def get_connection() -> sqlite3.Connection:
    conn = sqlite3.connect(db_path())
    conn.row_factory = sqlite3.Row
    return conn


def init_db() -> None:
    with closing(get_connection()) as conn, conn:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS notes (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                body TEXT NOT NULL DEFAULT '',
                owner TEXT NOT NULL DEFAULT 'demo',
                created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
            )
            """
        )


def create_note(title: str, body: str, owner: str = "demo") -> dict:
    with closing(get_connection()) as conn, conn:
        cur = conn.execute(
            "INSERT INTO notes (title, body, owner) VALUES (?, ?, ?)",
            (title, body, owner),
        )
        note_id = cur.lastrowid
    return get_note(note_id)


def get_note(note_id: int) -> dict | None:
    with closing(get_connection()) as conn:
        row = conn.execute(
            "SELECT id, title, body, owner, created_at FROM notes WHERE id = ?",
            (note_id,),
        ).fetchone()
    return dict(row) if row else None


def list_notes(owner: str = "demo") -> list[dict]:
    with closing(get_connection()) as conn:
        rows = conn.execute(
            "SELECT id, title, body, owner, created_at FROM notes WHERE owner = ? ORDER BY id",
            (owner,),
        ).fetchall()
    return [dict(r) for r in rows]


def search_notes(term: str, owner: str = "demo") -> list[dict]:
    """Find the caller's notes whose title contains the search term."""
    # TRAINING SEED S3: user input is placed straight into the SQL text. A term such as
    #   ' OR '1'='1' --
    # returns every note of every owner. The fix is a parameterized query (see the lab seed notes).
    query = (
        "SELECT id, title, body, owner, created_at FROM notes "
        f"WHERE owner = '{owner}' AND title LIKE '%{term}%' ORDER BY id"
    )
    with closing(get_connection()) as conn:
        rows = conn.execute(query).fetchall()
    return [dict(r) for r in rows]
