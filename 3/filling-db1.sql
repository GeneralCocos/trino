CREATE OR REPLACE PROCEDURE public.fill_db1(
    p_clients_count INT DEFAULT 1000,
    p_cards_count INT DEFAULT 2000,
    p_seed DOUBLE PRECISION DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_client_cnt BIGINT;
BEGIN
    IF p_seed IS NOT NULL THEN
        PERFORM setseed(p_seed);
    END IF;

    WITH gs AS (SELECT generate_series(1, p_clients_count) AS i)
    INSERT INTO public.clients(name, surname, email, phone, birth_date, employer)
    SELECT
      substr(md5(random()::text), 1, 8),
      substr(md5(random()::text), 1, 10),
      substr(md5(random()::text), 1, 6) || '_' || extract(epoch from clock_timestamp())::bigint || '@ex.com',
      '+79' || lpad((floor(random()*999999999))::text, 9, '0'),
      date '1970-01-01' + (random() * (date '2005-12-31' - date '1970-01-01'))::int,
      CASE WHEN random() < 0.6 THEN 'LLC_' || substr(md5(random()::text),1,6) ELSE NULL END
    FROM gs;

    DROP TABLE IF EXISTS _tmp_clients_pool;
    CREATE TEMP TABLE _tmp_clients_pool AS
    SELECT row_number() OVER ()::bigint AS rn, client_id
    FROM public.clients;
    SELECT count(*)::bigint INTO v_client_cnt FROM _tmp_clients_pool;
    CREATE INDEX ON _tmp_clients_pool(rn);

    WITH gs AS (SELECT generate_series(1, p_cards_count) AS i),
         rnd AS (SELECT i, (1 + floor(random() * v_client_cnt))::bigint AS rn_pick FROM gs)
    INSERT INTO public.cards(card_number, card_type, card_issue_date, card_expiry_date, client_id)
    SELECT
      lpad((4000000000000000::bigint + row_number() OVER ())::text, 16, '0'),
      (ARRAY['Visa','Mastercard','Mir','Maestro'])[ceil(random()*4)],
      (current_date - (random() * (365*5))::int),
      (current_date + (365*(2 + (random()*2)::int))::int),
      c.client_id
    FROM rnd
    JOIN _tmp_clients_pool c ON c.rn = rnd.rn_pick;
END;
$$;

CALL public.fill_db1(10000000, 10000000, 0.42);

BEGIN;
SET synchronous_commit = off;
SET session_replication_role = replica;
SET maintenance_work_mem = '2GB';
SET work_mem = '512MB';
SET temp_buffers = '512MB';
SET enable_parallel_append = on;
SET enable_parallel_hash = on;

CALL public.fill_db1(10000000, 10000000, 0.42);

SET session_replication_role = origin;
COMMIT;

VACUUM ANALYZE public.clients;
VACUUM ANALYZE public.cards;

