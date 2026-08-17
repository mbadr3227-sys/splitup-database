# SplitUp — Bill Splitting Database

A PostgreSQL database designed for a group expense-sharing application.
Built as the CS103 Databases portfolio project (Codecademy).

## Overview

This database models the core problem of shared expenses: several people
in a group pay for different things, and the system must track who paid
what, who owes what, and what remains outstanding.

It is the data layer for SplitUp, a React Native bill-splitting app I am
building.

## Schema

Seven tables:

| Table | Purpose |
|---|---|
| `users` | People using the app |
| `groups` | A set of people sharing expenses (flatmates, a trip) |
| `group_members` | Junction table resolving the many-to-many link |
| `categories` | Expense classification (groceries, utilities) |
| `expenses` | A single payment made by one person |
| `expense_splits` | One row per person per expense — their share |
| `settlements` | Actual money transferred between two people |

### Key design decisions

**Splits are rows, not a JSON column.** The central decision. Each expense
is decomposed into one row per participant in `expense_splits`. Storing
shares as a serialised blob would have made balance queries impossible
without application-side parsing. As rows, they can be filtered, aggregated
and indexed directly in SQL.

**Expenses and settlements are separate tables.** An expense is a debt
being created; a settlement is a debt being paid. Merging them would make
balance calculation ambiguous.

**All monetary columns use `NUMERIC(10,2)`, never floating point.**
Floats store approximations, which accumulate rounding errors across
transactions. `NUMERIC` stores exact decimal values.

## Constraints

- `UNIQUE (user_id, group_id)` — a person cannot join the same group twice
- `UNIQUE (expense_id, user_id)` — one share per person per expense
- `CHECK (total_amount > 0)` — no zero or negative expenses
- `CHECK (payer_id <> payee_id)` — nobody can settle a debt with themselves
- `ON DELETE CASCADE` on memberships and splits — no orphaned rows
- No cascade on `expenses.paid_by` — deliberately blocks deleting a user
  who has outstanding expenses, which would corrupt group balances

## Roles

`splitup_readonly` has `SELECT` only, following the principle of least
privilege. A reporting or analytics client never needs write access, so
a compromised read credential cannot destroy data.

## Indexes

| Index | Column | Reason |
|---|---|---|
| `idx_expenses_group` | `expenses(group_id)` | Every group view filters on this |
| `idx_splits_user` | `expense_splits(user_id)` | Balance queries aggregate per user |
| `idx_expenses_date` | `expenses(expense_date)` | Date-range reporting |

Indexes speed up reads at a small cost to writes, so they were added only
on columns actually used for filtering and joining.

## Example query — group balances

```sql
SELECT
    u.full_name,
    COALESCE(paid.total_paid, 0) AS paid,
    COALESCE(owed.total_owed, 0) AS owed,
    COALESCE(paid.total_paid, 0) - COALESCE(owed.total_owed, 0) AS balance
FROM users u
LEFT JOIN (
    SELECT paid_by, SUM(total_amount) AS total_paid
    FROM expenses GROUP BY paid_by
) paid ON paid.paid_by = u.user_id
LEFT JOIN (
    SELECT user_id, SUM(share_amount) AS total_owed
    FROM expense_splits GROUP BY user_id
) owed ON owed.user_id = u.user_id
ORDER BY balance DESC;
```

Result on the sample data:

| full_name | paid | owed | balance |
|---|---|---|---|
| Sara Ahmed | 90.00 | 50.00 | 40.00 |
| Mohamed Badr | 60.00 | 50.00 | 10.00 |
| Omar Hassan | 0 | 50.00 | -50.00 |

Balances sum to zero — every pound paid by one person is owed by others.

## Running it

```bash
psql -U postgres -c "CREATE DATABASE splitup_db;"
psql -U postgres -d splitup_db -f schema.sql
```

`schema.sql` is idempotent: it drops and rebuilds everything, so it can be
run repeatedly without error.

## Built with

PostgreSQL 18 · pgAdmin 4