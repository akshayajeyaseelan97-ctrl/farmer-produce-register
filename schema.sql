-- ============================================================
-- Farmer Producer Group - Produce Collection & Payment Register
-- Database Schema (SQLite)
-- ============================================================
-- Design decision (Task 3 justification):
-- We do NOT store a "status" (pending/paid) column on the
-- collections table that gets overwritten in place. Instead every
-- status change is appended as a new row in payment_status_history.
-- An overwritten column can only ever answer "what is true right
-- now"; it can never tell us how long a payment was pending, how
-- many times its status changed, or who changed it and when. Since
-- disputes in this problem are exactly about "what happened and
-- when", history must be additive, not overwritten.
-- ============================================================

PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS payment_status_history;
DROP TABLE IF EXISTS collections;
DROP TABLE IF EXISTS produce_types;
DROP TABLE IF EXISTS members;

-- ------------------------------------------------------------
-- Entity 1: members
-- A person who delivers produce to the collection point.
-- ------------------------------------------------------------
CREATE TABLE members (
    member_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    name          TEXT NOT NULL,
    phone         TEXT NOT NULL UNIQUE,
    village       TEXT,
    join_date     TEXT NOT NULL DEFAULT (date('now')),
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),

    CHECK (length(trim(name)) > 0),
    CHECK (length(trim(phone)) >= 10)
);

-- ------------------------------------------------------------
-- Entity 2: produce_types
-- The kind of produce being collected (rate can vary by type).
-- ------------------------------------------------------------
CREATE TABLE produce_types (
    produce_type_id INTEGER PRIMARY KEY AUTOINCREMENT,
    name            TEXT NOT NULL UNIQUE,
    unit            TEXT NOT NULL,               -- e.g. kg, quintal, litre
    default_rate    REAL NOT NULL CHECK (default_rate > 0)
);

-- ------------------------------------------------------------
-- Entity 3: collections
-- One delivery slip: a member brings a quantity of a produce
-- type on a given date at a given rate. amount is calculated
-- and stored (never trusted from the client) so every viewer
-- of a record sees the same number without recomputing it.
-- ------------------------------------------------------------
CREATE TABLE collections (
    collection_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    member_id        INTEGER NOT NULL,
    produce_type_id  INTEGER NOT NULL,
    quantity         REAL NOT NULL CHECK (quantity > 0),
    rate             REAL NOT NULL CHECK (rate > 0),
    amount           REAL NOT NULL CHECK (amount > 0),  -- quantity * rate, computed server-side
    collection_date  TEXT NOT NULL,
    notes            TEXT,
    created_at       TEXT NOT NULL DEFAULT (datetime('now')),

    FOREIGN KEY (member_id) REFERENCES members(member_id) ON DELETE RESTRICT,
    FOREIGN KEY (produce_type_id) REFERENCES produce_types(produce_type_id) ON DELETE RESTRICT,

    -- the same member cannot have two slips for the same produce
    -- on the same day; that would either be a duplicate entry or
    -- must be corrected into one record instead of two
    UNIQUE (member_id, produce_type_id, collection_date)
);

-- SQLite forbids non-deterministic functions such as date('now')
-- directly inside a CHECK constraint, so the "no future date" rule
-- is enforced with a trigger instead. A trigger, like a CHECK, is
-- enforced by the database itself no matter what writes to it -
-- the application layer also re-checks this before insert, but the
-- trigger is the backstop that holds even if that code is bypassed.
CREATE TRIGGER trg_collections_no_future_date
BEFORE INSERT ON collections
FOR EACH ROW
WHEN NEW.collection_date > date('now')
BEGIN
    SELECT RAISE(ABORT, 'collection_date cannot be in the future');
END;

-- ------------------------------------------------------------
-- Entity 4: payment_status_history
-- History-of-changes table. Instead of a mutable "status" column
-- on collections, every status change is a new row here. The
-- *current* status of a collection is the latest row for that
-- collection_id (see the v_collections_current view below).
-- ------------------------------------------------------------
CREATE TABLE payment_status_history (
    history_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    collection_id  INTEGER NOT NULL,
    status         TEXT NOT NULL CHECK (status IN ('pending', 'paid')),
    changed_at     TEXT NOT NULL DEFAULT (datetime('now')),
    changed_by     TEXT NOT NULL DEFAULT 'operator',

    FOREIGN KEY (collection_id) REFERENCES collections(collection_id) ON DELETE CASCADE
);

CREATE INDEX idx_collections_member ON collections(member_id);
CREATE INDEX idx_collections_produce ON collections(produce_type_id);
CREATE INDEX idx_history_collection ON payment_status_history(collection_id);

-- ------------------------------------------------------------
-- View: current status + member/produce info per collection,
-- used by the listing/search screen (Task 2).
-- "needs attention" ordering = pending payments first, oldest first.
-- ------------------------------------------------------------
CREATE VIEW v_collections_current AS
SELECT
    c.collection_id,
    c.member_id,
    m.name            AS member_name,
    m.phone           AS member_phone,
    c.produce_type_id,
    pt.name           AS produce_name,
    pt.unit           AS unit,
    c.quantity,
    c.rate,
    c.amount,
    c.collection_date,
    c.notes,
    c.created_at,
    COALESCE(
        (SELECT h.status FROM payment_status_history h
         WHERE h.collection_id = c.collection_id
         ORDER BY h.changed_at DESC, h.history_id DESC LIMIT 1),
        'pending'
    ) AS status
FROM collections c
JOIN members m ON m.member_id = c.member_id
JOIN produce_types pt ON pt.produce_type_id = c.produce_type_id;
