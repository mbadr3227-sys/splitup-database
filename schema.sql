-- SplitUp Database Schema
-- CS103 Databases Portfolio Project
-- PostgreSQL 18

-- ============================================
-- Clean slate (child tables dropped first)
-- ============================================

DROP TABLE IF EXISTS settlements CASCADE;
DROP TABLE IF EXISTS expense_splits CASCADE;
DROP TABLE IF EXISTS expenses CASCADE;
DROP TABLE IF EXISTS group_members CASCADE;
DROP TABLE IF EXISTS categories CASCADE;
DROP TABLE IF EXISTS groups CASCADE;
DROP TABLE IF EXISTS users CASCADE;

-- ============================================
-- Tables
-- ============================================

CREATE TABLE users (
    user_id     SERIAL PRIMARY KEY,
    full_name   TEXT NOT NULL,
    email       TEXT NOT NULL UNIQUE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE groups (
    group_id    SERIAL PRIMARY KEY,
    group_name  TEXT NOT NULL,
    currency    CHAR(3) NOT NULL DEFAULT 'GBP',
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE categories (
    category_id    SERIAL PRIMARY KEY,
    category_name  TEXT NOT NULL UNIQUE
);

CREATE TABLE group_members (
    membership_id  SERIAL PRIMARY KEY,
    user_id        INTEGER NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    group_id       INTEGER NOT NULL REFERENCES groups(group_id) ON DELETE CASCADE,
    member_role    TEXT NOT NULL DEFAULT 'member',
    CONSTRAINT unique_member_per_group UNIQUE (user_id, group_id)
);

CREATE TABLE expenses (
    expense_id    SERIAL PRIMARY KEY,
    group_id      INTEGER NOT NULL REFERENCES groups(group_id) ON DELETE CASCADE,
    paid_by       INTEGER NOT NULL REFERENCES users(user_id),
    category_id   INTEGER REFERENCES categories(category_id),
    total_amount  NUMERIC(10,2) NOT NULL CHECK (total_amount > 0),
    description   TEXT NOT NULL,
    expense_date  DATE NOT NULL DEFAULT CURRENT_DATE
);

CREATE TABLE expense_splits (
    split_id      SERIAL PRIMARY KEY,
    expense_id    INTEGER NOT NULL REFERENCES expenses(expense_id) ON DELETE CASCADE,
    user_id       INTEGER NOT NULL REFERENCES users(user_id),
    share_amount  NUMERIC(10,2) NOT NULL CHECK (share_amount >= 0),
    is_settled    BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT unique_user_per_expense UNIQUE (expense_id, user_id)
);

CREATE TABLE settlements (
    settlement_id  SERIAL PRIMARY KEY,
    group_id       INTEGER NOT NULL REFERENCES groups(group_id) ON DELETE CASCADE,
    payer_id       INTEGER NOT NULL REFERENCES users(user_id),
    payee_id       INTEGER NOT NULL REFERENCES users(user_id),
    amount         NUMERIC(10,2) NOT NULL CHECK (amount > 0),
    settled_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT no_self_payment CHECK (payer_id <> payee_id)
);

-- ============================================
-- Sample data
-- ============================================

INSERT INTO users (full_name, email) VALUES
  ('Mohamed Badr', 'mohamed@example.com'),
  ('Sara Ahmed',   'sara@example.com'),
  ('Omar Hassan',  'omar@example.com');

INSERT INTO groups (group_name, currency) VALUES
  ('Flatmates Durham', 'GBP');

INSERT INTO categories (category_name) VALUES
  ('Groceries'), ('Utilities'), ('Dining out');

INSERT INTO group_members (user_id, group_id) VALUES
  (1, 1), (2, 1), (3, 1);

INSERT INTO expenses (group_id, paid_by, category_id, total_amount, description) VALUES
  (1, 1, 1, 60.00, 'Weekly shop at Tesco'),
  (1, 2, 2, 90.00, 'Electricity bill');

INSERT INTO expense_splits (expense_id, user_id, share_amount) VALUES
  (1, 1, 20.00), (1, 2, 20.00), (1, 3, 20.00),
  (2, 1, 30.00), (2, 2, 30.00), (2, 3, 30.00);

-- ============================================
-- Read-only role (least privilege)
-- ============================================

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM splitup_readonly;
REVOKE ALL ON SCHEMA public FROM splitup_readonly;
REVOKE ALL ON DATABASE splitup_db FROM splitup_readonly;
DROP ROLE IF EXISTS splitup_readonly;

CREATE ROLE splitup_readonly WITH LOGIN PASSWORD 'change_me_before_use';

GRANT CONNECT ON DATABASE splitup_db TO splitup_readonly;
GRANT USAGE ON SCHEMA public TO splitup_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO splitup_readonly;

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX IF NOT EXISTS idx_expenses_group ON expenses(group_id);
CREATE INDEX IF NOT EXISTS idx_splits_user ON expense_splits(user_id);
CREATE INDEX IF NOT EXISTS idx_expenses_date ON expenses(expense_date);