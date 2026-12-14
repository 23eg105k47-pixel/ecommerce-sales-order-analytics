-- ============================================================================
-- Project: E-Commerce Sales and Order Analytics System
-- File:    transactions.sql
-- Engine:  MySQL 8.0+
-- Purpose: Demonstrates ACID transaction management using START TRANSACTION,
--          COMMIT, ROLLBACK, SAVEPOINT, and ROLLBACK TO SAVEPOINT.
-- Note:    Requires database_schema.sql, sample_data.sql, and
--          stored_procedures_triggers.sql to be executed first.
-- ============================================================================

USE ecommerce_analytics;

-- ============================================================================
-- SCENARIO 1: Successful Order Placement with COMMIT
-- Places an order via stored procedure (which uses START TRANSACTION / COMMIT),
-- inspects the result, and shows atomic inventory + payment + delivery updates.
-- ============================================================================

-- Check stock of Product 1 (Wireless Noise-Canceling Headphones) before order
SELECT product_id, product_name, stock_quantity
  FROM Products
 WHERE product_id = 1;

-- Place a valid order for Customer 10 buying 2 units of Product 1
CALL sp_place_single_item_order(10, 1, 2, 20.00, 'UPI', 'San Jose', @new_order_id);

-- Verify created Order, Order_Items, Payment, Delivery, and updated Stock
SELECT @new_order_id AS created_order_id;

SELECT o.order_id, o.total_amount, o.discount_amount, o.order_status,
       py.payment_status, py.amount_paid, d.delivery_status
  FROM Orders o
 INNER JOIN Payments py ON o.order_id = py.order_id
 INNER JOIN Deliveries d ON o.order_id = d.order_id
 WHERE o.order_id = @new_order_id;

SELECT product_id, product_name, stock_quantity AS stock_after_order
  FROM Products
 WHERE product_id = 1;

-- Clean up the test order: first cancel it (fires trg_after_order_status_cancel
-- to restore stock and mark payment refunded), then remove the test order row
-- so the baseline 100-order dataset stays intact.
UPDATE Orders
   SET order_status = 'Cancelled'
 WHERE order_id = @new_order_id;

DELETE FROM Orders
 WHERE order_id = @new_order_id;

-- ============================================================================
-- SCENARIO 2: Manual Transaction with SAVEPOINT and ROLLBACK TO SAVEPOINT
-- Demonstrates partial rollback when a second operation is aborted, while
-- committing the first valid operation.
-- ============================================================================

START TRANSACTION;

-- Step A: Apply a temporary price adjustment on Product 15
UPDATE Products
   SET price = 22.00
 WHERE product_id = 15;

SAVEPOINT sp_after_price_update;

-- Step B: Create a temporary order that we decide to undo via SAVEPOINT
INSERT INTO Orders (customer_id, order_date, total_amount, discount_amount, order_status, shipping_city)
VALUES (1, NOW(), 0.00, 0.00, 'Pending', 'New York');

-- Undo Step B while keeping Step A intact
ROLLBACK TO SAVEPOINT sp_after_price_update;

-- Revert Step A before committing so sample data baseline stays clean,
-- or COMMIT to persist the valid change:
UPDATE Products
   SET price = 20.00
 WHERE product_id = 15;

COMMIT;

-- ============================================================================
-- SCENARIO 3: Full ROLLBACK on Simulated Failure
-- Demonstrates rolling back an entire multi-step transaction so no partial
-- records remain in the database.
-- ============================================================================

START TRANSACTION;

-- Step 1: Deduct stock manually for Product 3
UPDATE Products
   SET stock_quantity = stock_quantity - 5
 WHERE product_id = 3;

-- Step 2: Insert a draft order
INSERT INTO Orders (customer_id, order_date, total_amount, discount_amount, order_status, shipping_city)
VALUES (5, NOW(), 275.00, 0.00, 'Pending', 'Phoenix');

-- Suppose payment gateway fails at this point -> Roll back everything!
ROLLBACK;

-- Confirm Product 3 stock is unchanged (still 160 minus prior sample orders? No, sample_data started at 160)
SELECT product_id, product_name, stock_quantity
  FROM Products
 WHERE product_id = 3;
