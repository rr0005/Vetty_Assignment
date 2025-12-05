/* =========================================================
   MYSQL – CREATE DATABASE, TABLES & ASSIGNMENT QUERIES
   ========================================================= */

-- Create database
CREATE DATABASE IF NOT EXISTS test_assignment;
USE test_assignment;

------------------------------------------------------------
-- TABLE: transactions
------------------------------------------------------------
DROP TABLE IF EXISTS items;
DROP TABLE IF EXISTS transactions;

CREATE TABLE transactions (
    transaction_id           BIGINT PRIMARY KEY,
    buyer_id                 BIGINT NOT NULL,
    store_id                 BIGINT NOT NULL,
    purchase_time            DATETIME NOT NULL,
    refund_time              DATETIME NULL,
    status                   VARCHAR(20) NOT NULL,  -- 'purchase','refunded'
    gross_transaction_value  DECIMAL(12,2) NOT NULL
);

------------------------------------------------------------
-- TABLE: items (transaction items)
------------------------------------------------------------
CREATE TABLE items (
    item_id        BIGINT PRIMARY KEY,
    transaction_id BIGINT NOT NULL,
    item_name      VARCHAR(255) NOT NULL,
    quantity       INT NOT NULL DEFAULT 1,
    CONSTRAINT fk_items_transactions
        FOREIGN KEY (transaction_id) REFERENCES transactions(transaction_id)
);

------------------------------------------------------------
-- Insert your snapshot data here (manually), e.g.
-- INSERT INTO transactions (...) VALUES (...);
-- INSERT INTO items (...) VALUES (...);
------------------------------------------------------------


/* =========================================================
   ASSIGNMENT QUERIES (MYSQL VERSION)
   ========================================================= */

------------------------------------------------------------
-- Q1. Count of purchases per month (excluding refunded purchases)
------------------------------------------------------------
SELECT
    DATE_FORMAT(purchase_time, '%Y-%m-01') AS purchase_month,
    COUNT(*) AS purchase_count
FROM transactions
WHERE status = 'purchase'
  AND (refund_time IS NULL OR status <> 'refunded')
GROUP BY DATE_FORMAT(purchase_time, '%Y-%m-01')
ORDER BY purchase_month;

------------------------------------------------------------
-- Q2. How many stores receive at least 5 orders in Oct 2020?
------------------------------------------------------------
WITH oct_2020_orders AS (
    SELECT store_id
    FROM transactions
    WHERE status = 'purchase'
      AND purchase_time >= '2020-10-01'
      AND purchase_time <  '2020-11-01'
)
SELECT
    COUNT(*) AS stores_with_at_least_5_orders
FROM (
    SELECT store_id
    FROM oct_2020_orders
    GROUP BY store_id
    HAVING COUNT(*) >= 5
) AS s;

------------------------------------------------------------
-- Q3. For each store, shortest interval (min) from purchase to refund
------------------------------------------------------------
SELECT
    store_id,
    MIN(TIMESTAMPDIFF(MINUTE, purchase_time, refund_time)) AS min_refund_interval_min
FROM transactions
WHERE refund_time IS NOT NULL
GROUP BY store_id
ORDER BY store_id;

------------------------------------------------------------
-- Q4. gross_transaction_value of every store’s first order
------------------------------------------------------------
WITH ranked_store_orders AS (
    SELECT
        t.*,
        ROW_NUMBER() OVER (
            PARTITION BY store_id
            ORDER BY purchase_time ASC, transaction_id ASC
        ) AS rn
    FROM transactions t
    WHERE status = 'purchase'
)
SELECT
    store_id,
    transaction_id,
    purchase_time,
    gross_transaction_value
FROM ranked_store_orders
WHERE rn = 1
ORDER BY store_id;

------------------------------------------------------------
-- Q5. Most popular item name on buyers’ first purchase
------------------------------------------------------------
WITH buyer_first_txn AS (
    SELECT
        t.*,
        ROW_NUMBER() OVER (
            PARTITION BY buyer_id
            ORDER BY purchase_time ASC, transaction_id ASC
        ) AS rn
    FROM transactions t
    WHERE status = 'purchase'
),
first_purchases AS (
    SELECT
        buyer_id,
        transaction_id
    FROM buyer_first_txn
    WHERE rn = 1
)
SELECT
    i.item_name,
    COUNT(*) AS times_ordered_on_first_purchase
FROM first_purchases fp
JOIN items i
  ON fp.transaction_id = i.transaction_id
GROUP BY i.item_name
ORDER BY times_ordered_on_first_purchase DESC, i.item_name ASC
LIMIT 1;

------------------------------------------------------------
-- Q6. Flag in transaction items indicating whether refund can be processed
--     Refund window: within 72 hours of purchase_time
------------------------------------------------------------
SELECT
    i.*,
    CASE
        WHEN t.refund_time IS NOT NULL
             AND TIMESTAMPDIFF(HOUR, t.purchase_time, t.refund_time) <= 72
        THEN 1  -- refund can be processed
        ELSE 0  -- refund cannot be processed
    END AS refund_process_flag
FROM items i
JOIN transactions t
  ON i.transaction_id = t.transaction_id;

------------------------------------------------------------
-- Q7. Rank by buyer_id in transaction items and filter second purchase
--     Ignore refunds.
------------------------------------------------------------
WITH buyer_purchases AS (
    SELECT
        t.*,
        ROW_NUMBER() OVER (
            PARTITION BY buyer_id
            ORDER BY purchase_time ASC, transaction_id ASC
        ) AS purchase_rank
    FROM transactions t
    WHERE status = 'purchase'
),
second_purchases AS (
    SELECT *
    FROM buyer_purchases
    WHERE purchase_rank = 2
)
SELECT
    i.*,
    bp.buyer_id,
    bp.purchase_time,
    bp.purchase_rank
FROM second_purchases bp
JOIN items i
  ON bp.transaction_id = i.transaction_id
ORDER BY bp.buyer_id, bp.purchase_time;

------------------------------------------------------------
-- Q8. Second transaction time per buyer (without MIN/MAX)
------------------------------------------------------------
WITH ordered_txns AS (
    SELECT
        buyer_id,
        transaction_id,
        purchase_time,
        ROW_NUMBER() OVER (
            PARTITION BY buyer_id
            ORDER BY purchase_time ASC, transaction_id ASC
        ) AS rn
    FROM transactions
    WHERE status = 'purchase'
)
SELECT
    buyer_id,
    transaction_id,
    purchase_time AS second_transaction_time
FROM ordered_txns
WHERE rn = 2
ORDER BY buyer_id;
