CREATE OR REPLACE PROCEDURE akbars.filling_db(
    p_clients_count INT,
    p_cards_count   INT,
    p_trans_count   INT,
    p_seed          DOUBLE PRECISION DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_client_cnt BIGINT;
    v_card_cnt   BIGINT;
BEGIN
    IF p_seed IS NOT NULL THEN
        PERFORM setseed(p_seed);
    END IF;

    INSERT INTO akbars.operations(operation_id, operation_name) VALUES
      (1,'пополнение'), (2,'покупка'), (3,'перевод'), (4,'снятие наличных')
    ON CONFLICT (operation_id) DO NOTHING;

    WITH gs AS (SELECT generate_series(1, p_clients_count) AS i)
    INSERT INTO akbars.clients(name, surname, email, phone, birth_date, employer)
    SELECT
      substr(md5(random()::text), 1, 8),
      substr(md5(random()::text), 1, 10),
      substr(md5(random()::text), 1, 6) || '_' || extract(epoch from clock_timestamp())::bigint || '@ex.com',
      '+79' || lpad((floor(random()*999999999))::text, 9, '0'),
      date '1970-01-01' + (random() * (date '2005-12-31' - date '1970-01-01'))::int,
      CASE WHEN random() < 0.6 THEN 'LLC_' || substr(md5(random()::text),1,6) ELSE NULL END
    FROM gs;


    DROP TABLE IF EXISTS tmp_clients_pool;
    CREATE TEMP TABLE tmp_clients_pool AS
    SELECT row_number() OVER ()::bigint AS rn, client_id
    FROM akbars.clients;
    SELECT count(*)::bigint INTO v_client_cnt FROM tmp_clients_pool;
    CREATE INDEX ON tmp_clients_pool(rn);

    WITH gs AS (SELECT generate_series(1, p_cards_count) AS i),
         rnd AS (SELECT i, (1 + floor(random() * v_client_cnt))::bigint AS rn_pick FROM gs)
    INSERT INTO akbars.cards(card_number, card_type, card_issue_date, card_expiry_date, client_id)
    SELECT
      lpad((4000000000000000::bigint + row_number() OVER ())::text, 16, '0'),
      (ARRAY['Visa','Mastercard','Mir','Maestro'])[ceil(random()*4)],
      (current_date - (random() * (365*5))::int),
      (current_date + (365*(2 + (random()*2)::int))::int),
      c.client_id
    FROM rnd
    JOIN tmp_clients_pool c ON c.rn = rnd.rn_pick;

    DROP TABLE IF EXISTS tmp_cards_pool;
    CREATE TEMP TABLE tmp_cards_pool AS
    SELECT row_number() OVER ()::bigint AS rn,
           card_id, card_issue_date, card_expiry_date
    FROM akbars.cards;
    SELECT count(*)::bigint INTO v_card_cnt FROM tmp_cards_pool;
    CREATE INDEX ON tmp_cards_pool(rn);

    DROP TABLE IF EXISTS tmp_candidates;
    CREATE TEMP TABLE tmp_candidates (
      candidate_id     BIGSERIAL PRIMARY KEY,
      card_id          BIGINT NOT NULL,
      transaction_date TIMESTAMP NOT NULL,
      amount           NUMERIC(14,2) NOT NULL,
      operation_id     SMALLINT NOT NULL
    );

    INSERT INTO tmp_candidates(card_id, transaction_date, amount, operation_id)
    WITH gs AS (SELECT generate_series(1, p_trans_count) AS i),
         rnd AS (SELECT i, (1 + floor(random() * v_card_cnt))::bigint AS rn_pick FROM gs)
    SELECT
      p.card_id,
      (
        p.card_issue_date::timestamp
        + (
            -180
            + floor(
                random() * GREATEST(1, ((p.card_expiry_date + 365) - p.card_issue_date))
              )
          )::int * interval '1 day'
      ),
      round( (10 + random()*4990)::numeric, 2),
      (ARRAY[1,2,3,4])[ceil(random()*4)]::smallint
    FROM rnd
    JOIN tmp_cards_pool p ON p.rn = rnd.rn_pick;

    CREATE INDEX ON tmp_candidates(card_id, transaction_date);

    DROP TABLE IF EXISTS tmp_walk_all;
    CREATE TEMP TABLE tmp_walk_all AS
    WITH RECURSIVE
    cand AS (
      SELECT
        tc.card_id, tc.transaction_date, tc.amount, tc.operation_id,
        CASE WHEN tc.operation_id = 1 THEN  1 ELSE -1 END::int AS delta_sign,
        cp.card_issue_date, cp.card_expiry_date
      FROM tmp_candidates tc
      JOIN tmp_cards_pool cp USING (card_id)
    ),
    ordered AS (
      SELECT
        card_id, transaction_date, amount, operation_id, delta_sign,
        card_issue_date, card_expiry_date,
        row_number() OVER (PARTITION BY card_id ORDER BY transaction_date, amount, operation_id) AS rn
      FROM cand
    ),
    walk AS (
      SELECT
        o.card_id, o.rn, o.transaction_date, o.amount, o.operation_id, o.delta_sign,
        o.card_issue_date, o.card_expiry_date,
        0::numeric(18,2) AS bal_before,
        CASE WHEN o.transaction_date > o.card_expiry_date THEN 'карта недействительна'
             WHEN (0 + o.delta_sign * o.amount) < 0 THEN 'недостаточно средств' ELSE NULL END AS reject_reason,
        CASE WHEN (o.transaction_date > o.card_expiry_date) OR ((0 + o.delta_sign * o.amount) < 0)
             THEN 0::numeric(18,2)
             ELSE (0 + o.delta_sign * o.amount)::numeric(18,2) END AS bal_after,
        (o.transaction_date <= o.card_expiry_date)
          AND ((0 + o.delta_sign*o.amount) >= 0) AS accepted
      FROM ordered o
      WHERE o.rn = 1
      UNION ALL
      SELECT
        o.card_id, o.rn, o.transaction_date, o.amount, o.operation_id, o.delta_sign,
        o.card_issue_date, o.card_expiry_date,
        w.bal_after,
        CASE WHEN o.transaction_date > o.card_expiry_date THEN 'карта недействительна'
             WHEN (w.bal_after + o.delta_sign * o.amount) < 0 THEN 'недостаточно средств' ELSE NULL END,
        CASE WHEN (o.transaction_date > o.card_expiry_date)
              OR ((w.bal_after + o.delta_sign * o.amount) < 0)
             THEN w.bal_after
             ELSE (w.bal_after + o.delta_sign * o.amount)::numeric(18,2) END,
        (o.transaction_date <= o.card_expiry_date)
          AND ((w.bal_after + o.delta_sign*o.amount) >= 0)
      FROM ordered o
      JOIN walk w
        ON w.card_id = o.card_id
       AND o.rn = w.rn + 1
    )
    SELECT * FROM walk;

    INSERT INTO akbars.transactions(transaction_date, amount, card_id, operation_id)
    SELECT transaction_date, amount, card_id, operation_id
    FROM tmp_walk_all
    WHERE accepted = TRUE;

    INSERT INTO akbars.txn_rejections(card_id, operation_id, amount, transaction_date, reason)
    SELECT card_id, operation_id, amount, transaction_date,
           COALESCE(reject_reason, 'отклонено по правилу')
    FROM tmp_walk_all
    WHERE accepted = FALSE;
END;
$$;



BEGIN;
SET synchronous_commit = off;
SET session_replication_role = replica;
SET maintenance_work_mem = '2GB';
SET work_mem = '512MB';
SET temp_buffers = '512MB';
SET enable_parallel_append = on;

CALL akbars.filling_db(10000000, 10000000, 10000000, 0.42);

SET session_replication_role = origin;
COMMIT;

VACUUM ANALYZE akbars.clients;
VACUUM ANALYZE akbars.cards;
VACUUM ANALYZE akbars.transactions;


