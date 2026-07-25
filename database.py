"""
database.py
Small helper module: connects to the SQLite database file and
(re)builds it from schema.sql + seed.sql when asked to.
"""
import sqlite3
import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(BASE_DIR, "register.db")
SCHEMA_PATH = os.path.join(BASE_DIR, "schema.sql")
SEED_PATH = os.path.join(BASE_DIR, "seed.sql")


def get_connection():
    """Return a new connection with foreign keys enforced and
    rows accessible by column name."""
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


def init_db(seed=True):
    """Drop and recreate every table from schema.sql, then load
    seed.sql if seed=True. Safe to run multiple times."""
    conn = get_connection()
    with open(SCHEMA_PATH, "r") as f:
        conn.executescript(f.read())
    if seed:
        with open(SEED_PATH, "r") as f:
            conn.executescript(f.read())
    conn.commit()
    conn.close()


if __name__ == "__main__":
    init_db(seed=True)
    print(f"Database initialised at {DB_PATH}")
