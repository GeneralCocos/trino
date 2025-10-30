CREATE SCHEMA IF NOT EXISTS akbars;
SET search_path TO akbars;

CREATE TABLE IF NOT EXISTS operations (
  operation_id   SMALLINT PRIMARY KEY,
  operation_name TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS clients (
  client_id   BIGSERIAL PRIMARY KEY,
  name        TEXT NOT NULL,
  surname     TEXT NOT NULL,
  email       TEXT NOT NULL,
  phone       TEXT NOT NULL,
  birth_date  DATE NOT NULL,
  employer    TEXT
);

CREATE TABLE IF NOT EXISTS cards (
  card_id          BIGSERIAL PRIMARY KEY,
  card_number      VARCHAR(16) NOT NULL,
  card_type        TEXT NOT NULL,
  card_issue_date  DATE NOT NULL,
  card_expiry_date DATE NOT NULL,
  client_id        BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS transactions (
  transaction_id   BIGSERIAL PRIMARY KEY,
  transaction_date TIMESTAMP NOT NULL,
  amount           NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  card_id          BIGINT NOT NULL,
  operation_id     SMALLINT NOT NULL);

CREATE TABLE IF NOT EXISTS txn_rejections (
  rejection_id     BIGSERIAL PRIMARY KEY,
  card_id          BIGINT NOT NULL,
  operation_id     SMALLINT NOT NULL,
  amount           NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  transaction_date TIMESTAMP NOT NULL,
  reason           TEXT NOT NULL,
  created_at       TIMESTAMP DEFAULT now());

