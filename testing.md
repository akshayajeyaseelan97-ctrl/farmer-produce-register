# Task 5 — Integration & Constraint Testing

All tests below were run against the seeded database
(`backend/seed.sql`) with the Flask server running locally
(`python3 app.py`).

## 1. Main flow, start to finish

**Action:** Submitted a new slip through the UI (and the equivalent
API call) for member "Sunita Deshmukh", produce "Tur Dal", quantity
`1.5` quintal, rate `₹8600`.

**Request:**
```
POST /api/collections
{"member_id":2,"produce_type_id":3,"quantity":1.5,"rate":8600,
 "collection_date":"2026-07-24","notes":"test valid"}
```

**Result:** `201 Created`, record saved with `amount: 12900.0`, and
it appeared instantly in the Register tab, sorted among the pending
records. ✅ Confirms the full path: form → validation → server
calculation → storage → listing.

## 2. Each invalid insert the constraints are meant to stop

| # | Attempted (invalid) insert | Exact error returned |
|---|---|---|
| 1 | Quantity = `0` | `{"error": "Quantity must be greater than zero"}` |
| 2 | `collection_date` = `2099-01-01` (future) | `{"error": "collection_date cannot be in the future"}` — raised by the `trg_collections_no_future_date` database trigger via the app's own pre-check |
| 3 | `member_id` = `999` (does not exist) | `{"error": "No member exists with id 999"}` |
| 4 | Same `member_id` + `produce_type_id` + `collection_date` as an existing row (member 3, produce 1, date 2026-07-15) | `{"error": "A collection record for this member, produce type and date already exists"}` — surfaced from the SQLite `UNIQUE` constraint via `sqlite3.IntegrityError` |

Raw constraint behaviour was also tested directly against SQLite
(bypassing the Flask app entirely, using Python's `sqlite3` module)
to confirm the *database itself* — not just the Flask code — rejects
these, then every change was rolled back:

```
quantity = 0        -> IntegrityError: CHECK constraint failed: quantity > 0
nonexistent member  -> IntegrityError: FOREIGN KEY constraint failed
future date         -> IntegrityError: collection_date cannot be in the future
duplicate slip      -> IntegrityError: UNIQUE constraint failed:
                        collections.member_id, collections.produce_type_id,
                        collections.collection_date
```

## 3. A valid record still inserts after the invalid attempts

**Action:** Immediately after test #4 above, submitted a *different*
valid date for the same member/produce (`2026-07-24` instead of the
already-used `2026-07-15`).

**Result:** `201 Created` — confirms the constraints reject only the
specific bad data, not the table or connection generally.

## 4. Checking one calculated figure by hand

Seed record `collection_id = 4`: member "Vithal Jadhav", produce
"Tur Dal", quantity `2.0` quintal, rate `₹8600` per quintal.

- **By hand:** 2.0 × 8600 = **17,200**
- **Server-calculated `amount` field:** `17200.0`

✅ Matches. This is the figure the group secretary would act on to
pay the member, so it was checked first.

## 5. Loading / empty / error states

- **Loading:** the Register tab shows "Loading…" in the result count
  while the fetch is in flight (visible on a throttled connection).
- **Empty:** searching for a member/produce that doesn't exist
  (e.g. `q=zzz`) shows "0 records shown" and an explicit
  "No matching records. Try clearing the search or filter." message
  instead of a blank grid.
- **Error:** stopping the Flask server and reloading the Register
  tab shows "Could not load the register. Is the server running?"
  instead of a silently blank page. The New Slip form shows an
  equivalent message if the reference-data fetch fails.

## 6. Status history instead of an overwritten column

**Action:** Marked `collection_id = 2` (Ramesh Patil, Cotton) as paid.

**Result:** A new row was appended to `payment_status_history`
(`status = 'paid', changed_by = 'secretary'`); the original
`status = 'pending'` row from when the slip was first recorded is
still present. `v_collections_current` correctly reports the
*latest* status (`paid`) while the full history remains queryable —
e.g. to answer "how long was this pending before it was paid?".
