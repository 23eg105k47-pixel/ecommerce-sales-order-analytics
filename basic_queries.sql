-- ============================================================================
-- Project: E-Commerce Sales and Order Analytics System
-- File:    basic_queries.sql
-- Engine:  MySQL 8.0+
-- Purpose: Demonstrates DDL, DML (INSERT, UPDATE, DELETE), and DQL
--          (SELECT, DISTINCT, WHERE, ORDER BY, GROUP BY, HAVING, Aggregates,
--          and CASE statements).
-- ============================================================================

USE ecommerce_analytics;

-- ============================================================================
-- SECTION 1: DDL & DML OPERATIONS (CREATE, INSERT, UPDATE, DELETE)
-- Uses a temporary audit table and a demo customer record so the core
-- sample dataset remains untouched for downstream analytics scripts.
-- ============================================================================

-- 1.1 CREATE TABLE (DDL): Temporary promotional campaign tracking table
CREATE TABLE IF NOT EXISTS Promo_Campaigns (
    campaign_id   INT AUTO_INCREMENT PRIMARY KEY,
    campaign_name VARCHAR(100) NOT NULL,
    discount_pct  DECIMAL(5, 2) NOT NULL CHECK (discount_pct BETWEEN 0 AND 100),
    is_active     BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB;

-- 1.2 INSERT (DML): Add a sample campaign and a test customer
INSERT INTO Promo_Campaigns (campaign_name, discount_pct, is_active)
VALUES ('Winter Clearance 2026', 15.00, TRUE);

INSERT INTO Customers (first_name, last_name, email, phone, city, state, signup_date, account_status)
VALUES ('Test', 'User', 'test.user.demo@example.com', '555-999-0001', 'Austin', 'TX', CURDATE(), 'Active');

-- 1.3 UPDATE (DML): Update the test customer's city and account status
UPDATE Customers
   SET city = 'Dallas',
       account_status = 'Inactive'
 WHERE email = 'test.user.demo@example.com';

-- 1.4 DELETE & DROP (DML / DDL): Clean up demo records
DELETE FROM Customers
 WHERE email = 'test.user.demo@example.com';

DROP TABLE IF EXISTS Promo_Campaigns;

-- ============================================================================
-- SECTION 2: SELECT, DISTINCT, WHERE, AND ORDER BY (DQL)
-- ============================================================================

-- 2.1 Retrieve distinct cities where customers are registered
SELECT DISTINCT city, state
  FROM Customers
 ORDER BY state ASC, city ASC;

-- 2.2 Retrieve distinct payment methods used across all orders
SELECT DISTINCT payment_method
  FROM Payments
 ORDER BY payment_method;

-- 2.3 List active Electronics products priced above $100, sorted highest first
SELECT
    product_id,
    sku,
    product_name,
    price,
    stock_quantity
  FROM Products
 WHERE category_id = 1
   AND is_active = TRUE
   AND price > 100.00
 ORDER BY price DESC;

-- 2.4 Identify products with low stock (fewer than 60 units remaining)
SELECT
    product_id,
    sku,
    product_name,
    stock_quantity,
    CASE
        WHEN stock_quantity < 40 THEN 'Critical Stock'
        WHEN stock_quantity < 60 THEN 'Low Stock'
        ELSE 'Healthy'
    END AS stock_alert_level
  FROM Products
 WHERE stock_quantity < 60
 ORDER BY stock_quantity ASC;

-- ============================================================================
-- SECTION 3: AGGREGATE FUNCTIONS, GROUP BY, HAVING, AND CASE STATEMENTS
-- ============================================================================

-- 3.1 Overall Order & Revenue Metrics (COUNT, SUM, AVG, MIN, MAX)
SELECT
    COUNT(*) AS total_valid_orders,
    SUM(total_amount) AS gross_order_value,
    SUM(discount_amount) AS total_discounts_given,
    SUM(total_amount - discount_amount) AS net_revenue,
    ROUND(AVG(total_amount - discount_amount), 2) AS average_order_value,
    MIN(total_amount - discount_amount) AS smallest_order_net,
    MAX(total_amount - discount_amount) AS largest_order_net
  FROM Orders
 WHERE order_status NOT IN ('Cancelled', 'Returned');

-- 3.2 Order Count and Revenue Breakdown by Order Status
SELECT
    order_status,
    COUNT(*) AS order_count,
    SUM(total_amount - discount_amount) AS total_net_amount
  FROM Orders
 GROUP BY order_status
 ORDER BY order_count DESC;

-- 3.3 Payment Method Summary (GROUP BY + HAVING)
-- Shows payment methods with at least 5 completed transactions
SELECT
    payment_method,
    COUNT(*) AS completed_transactions,
    SUM(amount_paid) AS total_collected,
    ROUND(AVG(amount_paid), 2) AS avg_transaction_value
  FROM Payments
 WHERE payment_status = 'Completed'
 GROUP BY payment_method
HAVING COUNT(*) >= 5
 ORDER BY total_collected DESC;

-- 3.4 Customer Geographic Distribution (States with 3 or more customers)
SELECT
    state,
    COUNT(*) AS customer_count
  FROM Customers
 GROUP BY state
HAVING COUNT(*) >= 3
 ORDER BY customer_count DESC, state ASC;

-- 3.5 Price Tier Classification Using CASE Statement
SELECT
    CASE
        WHEN price < 50.00  THEN 'Budget (< $50)'
        WHEN price <= 150.00 THEN 'Mid-Range ($50 - $150)'
        ELSE 'Premium (> $150)'
    END AS price_tier,
    COUNT(*) AS product_count,
    ROUND(AVG(price), 2) AS avg_tier_price,
    SUM(stock_quantity) AS total_units_in_stock
  FROM Products
 GROUP BY
    CASE
        WHEN price < 50.00  THEN 'Budget (< $50)'
        WHEN price <= 150.00 THEN 'Mid-Range ($50 - $150)'
        ELSE 'Premium (> $150)'
    END
 ORDER BY avg_tier_price ASC;
