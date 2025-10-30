CREATE OR REPLACE PROCEDURE public.fill_db2(
    p_trans_count  INT,
    p_card_id_max  BIGINT,
    p_days_back    INT DEFAULT 365,
    p_seed         DOUBLE PRECISION DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_seed IS NOT NULL THEN
        PERFORM setseed(p_seed);
    END IF;

    INSERT INTO public.operations(operation_id, operation_name) VALUES
      (1,'пополнение'), (2,'покупка'), (3,'перевод'), (4,'снятие наличных')
    ON CONFLICT (operation_id) DO NOTHING;

    INSERT INTO public.transactions (transaction_date, amount, card_id, operation_id)
    SELECT
      (
        (current_date - (floor(random() * GREATEST(1, p_days_back))::int) * interval '1 day')::timestamp
        + (floor(random()*24)::int)  * interval '1 hour'
        + (floor(random()*60)::int)  * interval '1 minute'
        + (floor(random()*60)::int)  * interval '1 second'
      ) AS transaction_date,
      CAST(10 + random()*4990 AS numeric(14,2)) AS amount,
      GREATEST(1, floor(random() * p_card_id_max))::bigint AS card_id,
      (ARRAY[1,2,3,4])[ceil(random()*4)]::smallint AS operation_id
    FROM generate_series(1, p_trans_count);
END;
$$;

CALL public.fill_db2(10000000, 10000000, 730, 0.42);

BEGIN;
SET synchronous_commit = off;
SET session_replication_role = replica;
SET maintenance_work_mem = '2GB';
SET work_mem = '512MB';
SET temp_buffers = '512MB';
SET enable_parallel_append = on;
SET enable_parallel_hash = on;

CALL public.fill_db2(10000000, 10000000, 730, 0.42);

SET session_replication_role = origin;
COMMIT;

VACUUM ANALYZE public.transactions;
VACUUM ANALYZE public.operations;
