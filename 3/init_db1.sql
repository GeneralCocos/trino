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
    client_id        BIGINT NOT NULL REFERENCES clients(client_id)
);


