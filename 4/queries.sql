INSERT INTO sqltrinomigr2.akbars.transactions (transaction_id, transaction_date, amount, card_id, operation_id)
SELECT
  t.transaction_id,
  t.transaction_date,
  t.amount,
  t.card_id,
  t.operation_id
FROM sqltrinomigr1.akbars.transactions t
WHERE t.transaction_date >= DATE '2023-01-01'
  AND t.amount > 100;




