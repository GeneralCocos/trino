CREATE TABLE IF NOT EXISTS operations (
    operation_id   SMALLINT PRIMARY KEY,
    operation_name TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS transactions (
    transaction_id   BIGSERIAL PRIMARY KEY,
    transaction_date TIMESTAMP NOT NULL,
    amount           NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    card_id          BIGINT NOT NULL,
    operation_id     SMALLINT NOT NULL REFERENCES operations(operation_id)
);






