# Farmer Producer Group — Collection & Payment Register

**SIH 2026 Internal Practical Assessment** · Akshaya J · Reg 411623104003 · PDKVCET CSE PDKV

## The problem, in two lines

A farmer producer group records each member's produce delivery on a
paper slip, then calculates payments later from a bundle of slips —
which is slow and, because nobody can check a record against
anything, leads to disputes over how much a member actually brought.

## What this is

A collection register: an operator records every delivery (member,
produce, quantity, rate) as it happens, the amount owed is
calculated by the server so everyone sees the same number, and the
group secretary can search and filter the register to see who is
still owed money.

---

## How to run it

**Requirements:** Python 3.10+ (uses only the standard library's
`sqlite3` plus Flask — no separate database server to install).

```bash
# 1. Clone this repository, then from its root:
cd backend
pip install -r requirements.txt

# 2. Build the database from the schema and load sample data
python3 database.py

# 3. Start the server
python3 app.py
```

Open **http://127.0.0.1:5000** in a browser. The frontend (plain
HTML/CSS/JS, no build step) is served directly by Flask from the
`frontend/` folder.

To start over with a fresh database at any point:
```bash
rm backend/register.db
python3 backend/database.py
```

---

## What every field means

| Field | Meaning |
|---|---|
| **Member** | The person who delivered produce. Selected from the group's registered, active members. |
| **Produce** | The type of produce delivered (e.g. Soybean, Cotton, Tur Dal, Orange). Choosing it fills in that produce's usual rate as a starting point. |
| **Quantity** | How much was delivered, in that produce's unit (quintal or kg). Must be greater than zero. |
| **Rate** | The agreed price per unit **on that day** — rates can move week to week, so this is recorded per slip, not just looked up from the produce type. |
| **Amount due** | `Quantity × Rate`, **calculated by the server**, never typed in by the operator. This is the number the member is owed. |
| **Date collected** | The day the delivery happened. Cannot be in the future. |
| **Notes** | Optional free text — e.g. "slightly damp, rate adjusted". |
| **Status** | `pending` until the secretary marks a slip as paid; every status change is kept, not overwritten (see below). |

## How the derived figure is calculated

The only derived figure in this register is the **amount due**:

```
amount = quantity × rate
```

This is calculated **only on the server** (`backend/app.py`,
`create_collection`), from the quantity and rate the operator
entered — the client-side number shown while typing is just a
preview and is recalculated and re-validated on save. This matters
because it is the one thing that makes the register trustworthy: if
the calculation happened in the browser, two people could see two
different numbers for the same slip depending on what device
entered it.

## Database design

See [`docs/ER_diagram.md`](docs/ER_diagram.md) for the full ER
diagram and the reasoning behind it. In short: `members`,
`produce_types`, `collections`, and `payment_status_history` are
four separate tables rather than one wide table, specifically so
that a payment's status is a **history that is appended to**, not a
column that gets silently overwritten — the same principle the
problem statement is asking for when it says a member's contribution
needs a record that can be checked.

Schema with all constraints: [`backend/schema.sql`](backend/schema.sql)
Sample data: [`backend/seed.sql`](backend/seed.sql)

## Testing

See [`docs/testing.md`](docs/testing.md) for the full integration
and constraint test log — including the exact database errors
returned for each invalid insert the schema is meant to stop, and a
by-hand check of one calculated amount against the stored value.

## API summary

| Method | Endpoint | Purpose |
|---|---|---|
| `GET` | `/api/members` | List active members for the form |
| `GET` | `/api/produce-types` | List produce types and default rates |
| `POST` | `/api/collections` | Record a new delivery (validated + calculated server-side) |
| `GET` | `/api/collections?q=&status=` | Search/filter the register, ordered pending-first |
| `GET` | `/api/collections/<id>` | Fetch one record |
| `POST` | `/api/collections/<id>/mark-paid` | Append a `paid` status history row |
| `GET` | `/api/health` | Basic server/database health check |

## What is not finished

- No login/authentication — this Easy-level build assumes a single
  trusted operator at the collection point, as the brief describes.
- No editing or deleting of an existing slip once saved (only new
  slips and marking-as-paid), to keep the audit trail simple to
  reason about for this assessment.
- No printable/exportable statement-per-member view — the register
  screen covers "list, search, filter" as scoped by Task 2, but a
  dedicated per-member printable statement was out of scope for the
  two-day timeframe.

## Project structure

```
backend/
  app.py           Flask API — validation, calculation, routes
  database.py      builds the SQLite database from schema + seed
  schema.sql       tables, constraints, trigger, view
  seed.sql         sample members / produce types / collections
  requirements.txt
frontend/
  index.html       New Slip + Register screens
  style.css
  app.js
docs/
  ER_diagram.md    entity-relationship diagram + design justification
  testing.md       Task 5 integration & constraint test log
screenshots/        (add your own screenshots here before submitting)
```
