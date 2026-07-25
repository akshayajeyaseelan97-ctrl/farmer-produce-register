# ER Diagram — Farmer Producer Group Collection Register

This renders automatically when viewed on GitHub (no extra tool needed).
It was designed with the entities/relationships also sketched on
[dbdiagram.io](https://dbdiagram.io) style thinking before being written here.

```mermaid
erDiagram
    MEMBERS ||--o{ COLLECTIONS : "delivers"
    PRODUCE_TYPES ||--o{ COLLECTIONS : "is collected as"
    COLLECTIONS ||--o{ PAYMENT_STATUS_HISTORY : "has status changes"

    MEMBERS {
        int member_id PK
        string name
        string phone UK
        string village
        string join_date
        int is_active
    }

    PRODUCE_TYPES {
        int produce_type_id PK
        string name UK
        string unit
        real default_rate
    }

    COLLECTIONS {
        int collection_id PK
        int member_id FK
        int produce_type_id FK
        real quantity
        real rate
        real amount
        string collection_date
        string notes
        string created_at
    }

    PAYMENT_STATUS_HISTORY {
        int history_id PK
        int collection_id FK
        string status
        string changed_at
        string changed_by
    }
```

## Design decision (why 4 tables, not 1)

Everything could have been squeezed into a single wide `collections`
table with a `member_name`, `status`, and `paid_on` column bolted
on. We didn't do that, for two reasons:

1. **Members and produce types are their own entities.** A member's
   phone number or a produce type's default rate is a fact about
   that member/produce, not about any one delivery. Repeating it on
   every row invites the data to drift out of sync across rows and
   makes correcting a phone number a multi-row update instead of a
   one-row fix.

2. **Payment status is a history, not a fact.** The problem
   statement's whole complaint is "a member says they brought more
   than the record shows, and there is no way to check" — i.e. a
   trust problem caused by records nobody can verify. A `status`
   column that gets overwritten from `pending` to `paid` has exactly
   the same weakness: it can't show *when* it was marked paid, *who*
   marked it, or whether it was ever reversed. `payment_status_history`
   keeps every change as its own row, so the current status is just
   "the latest row for this collection", and the full history is
   still there if a dispute needs it.

The `UNIQUE(member_id, produce_type_id, collection_date)` constraint
on `collections` also reflects a real-world rule: one member cannot
have two separate slips for the same produce on the same day — that
would be a duplicate entry of the same slip, not two real deliveries.
