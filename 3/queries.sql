EXPLAIN
SELECT
  c.card_type,
  o.operation_name,
  count(*) AS txn_cnt,
  round(sum(t.amount),2) AS total_amount
FROM postg2.public.transactions t
JOIN postg1.public.cards       c ON c.card_id = t.card_id
JOIN postg2.public.operations  o ON o.operation_id = t.operation_id
WHERE t.transaction_date >= date '2023-01-01'
GROUP BY 1,2
ORDER BY total_amount DESC
LIMIT 10;



SET SESSION join_distribution_type = 'BROADCAST';

EXPLAIN
SELECT /*+ BROADCAST(c) */
  c.card_type,
  count(*) AS txn_cnt
FROM postg2.public.transactions t
JOIN postg1.public.cards c ON c.card_id = t.card_id
WHERE t.amount > 100
GROUP BY 1;



SET SESSION join_distribution_type = 'PARTITIONED';

EXPLAIN
SELECT
  date_trunc('month', t.transaction_date) AS mon,
  c.card_type,
  sum(t.amount) AS amt
FROM postg2.public.transactions t
JOIN postg1.public.cards c ON c.card_id = t.card_id
GROUP BY 1,2
ORDER BY mon, c.card_type;



SET SESSION join_distribution_type = 'PARTITIONED';

EXPLAIN ANALYZE
SELECT
  o.operation_name,
  c.card_type,
  count(*) AS cnt,
  round(avg(t.amount),2) AS avg_amount
FROM postg2.public.transactions t
JOIN postg1.public.cards      c ON c.card_id = t.card_id
JOIN postg2.public.operations o ON o.operation_id = t.operation_id
WHERE t.amount BETWEEN 50 AND 500
  AND t.transaction_date >= date '2023-01-01'
GROUP BY 1,2
ORDER BY cnt DESC
LIMIT 20;


