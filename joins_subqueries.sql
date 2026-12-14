-- ============================================================================
-- Project: E-Commerce Sales and Order Analytics System
-- File:    joins_subqueries.sql
-- Engine:  MySQL 8.0+
-- Purpose: Demonstrates INNER JOIN, LEFT JOIN, RIGHT JOIN, multi-table joins,
--          standard subqueries, and correlated subqueries.
-- ============================================================================

USE ecommerce_analytics;

-- ============================================================================
-- SECTION 1: JOIN OPERATIONS (INNER, LEFT, RIGHT)
-- ============================================================================

-- 1.1 INNER JOIN: Detailed Order Line-Item Breakdown (Orders + Customers + Products + Categories)
SELECT
    o.order_id,
    DATE(o.order_date) AS order_date,
    CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
    p.product_name,
    ca.category_name,
    oi.quantity,
    oi.unit_price,
    (oi.quantity * oi.unit_price) AS line_total,
    o.order_status
  FROM Orders o
 INNER JOIN Customers cu
    ON o.customer_id = cu.customer_id
 INNER JOIN Order_Items oi
    ON o.order_id = oi.order_id
 INNER JOIN Products p
    ON oi.product_id = p.product_id
 INNER JOIN Categories ca
    ON p.category_id = ca.category_id
 WHERE o.order_id <= 10
 ORDER BY o.order_id, oi.order_item_id;

-- 1.2 LEFT JOIN: Identify Products That Have Never Been Purchased
-- Preserves all products and filters where no matching Order_Items row exists.
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    ca.category_name,
    s.seller_name,
    p.price,
    p.stock_quantity
  FROM Products p
 INNER JOIN Categories ca
    ON p.category_id = ca.category_id
 INNER JOIN Sellers s
    ON p.seller_id = s.seller_id
  LEFT JOIN Order_Items oi
    ON p.product_id = oi.product_id
 WHERE oi.order_item_id IS NULL
 ORDER BY p.product_id;

-- 1.3 LEFT JOIN: Identify Customers Who Have Never Placed an Order
SELECT
    cu.customer_id,
    CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
    cu.email,
    cu.city,
    cu.state,
    cu.signup_date,
    cu.account_status
  FROM Customers cu
  LEFT JOIN Orders o
    ON cu.customer_id = o.customer_id
 WHERE o.order_id IS NULL
 ORDER BY cu.customer_id;

-- 1.4 RIGHT JOIN: Customer Order Coverage Audit
-- Demonstrates RIGHT JOIN by keeping all Customers on the right side
-- and showing order counts (including 0 for customers with no orders).
SELECT
    cu.customer_id,
    CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
    cu.account_status,
    COUNT(o.order_id) AS total_orders,
    COALESCE(SUM(o.total_amount - o.discount_amount), 0.00) AS total_net_spent
  FROM Orders o
 RIGHT JOIN Customers cu
    ON o.customer_id = cu.customer_id
 GROUP BY
    cu.customer_id,
    cu.first_name,
    cu.last_name,
    cu.account_status
 ORDER BY total_orders ASC, cu.customer_id ASC;

-- ============================================================================
-- SECTION 2: SUBQUERIES & CORRELATED SUBQUERIES
-- ============================================================================

-- 2.1 Scalar Subquery: Orders Exceeding the Overall Average Order Value
SELECT
    o.order_id,
    CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
    DATE(o.order_date) AS order_date,
    (o.total_amount - o.discount_amount) AS net_amount,
    o.order_status
  FROM Orders o
 INNER JOIN Customers cu
    ON o.customer_id = cu.customer_id
 WHERE o.order_status NOT IN ('Cancelled', 'Returned')
   AND (o.total_amount - o.discount_amount) > (
       SELECT AVG(total_amount - discount_amount)
         FROM Orders
        WHERE order_status NOT IN ('Cancelled', 'Returned')
   )
 ORDER BY net_amount DESC
 LIMIT 15;

-- 2.2 NOT EXISTS Subquery: Products Never Purchased (Alternative to LEFT JOIN)
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    p.price
  FROM Products p
 WHERE NOT EXISTS (
       SELECT 1
         FROM Order_Items oi
        WHERE oi.product_id = p.product_id
 );

-- 2.3 NOT IN Subquery: Customers Who Have Not Placed Any Orders
SELECT
    customer_id,
    CONCAT(first_name, ' ', last_name) AS customer_name,
    email,
    signup_date
  FROM Customers
 WHERE customer_id NOT IN (
       SELECT DISTINCT customer_id
         FROM Orders
        WHERE customer_id IS NOT NULL
 )
 ORDER BY customer_id;

-- 2.4 Correlated Subquery: Each Customer's Most Recent Order
-- The inner query references o_outer.customer_id for each customer row.
SELECT
    o_outer.customer_id,
    CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
    o_outer.order_id AS latest_order_id,
    o_outer.order_date AS latest_order_date,
    (o_outer.total_amount - o_outer.discount_amount) AS net_amount,
    o_outer.order_status
  FROM Orders o_outer
 INNER JOIN Customers cu
    ON o_outer.customer_id = cu.customer_id
 WHERE o_outer.order_date = (
       SELECT MAX(o_inner.order_date)
         FROM Orders o_inner
        WHERE o_inner.customer_id = o_outer.customer_id
 )
 ORDER BY o_outer.order_date DESC
 LIMIT 20;

-- 2.5 Correlated Subquery: Products Priced Above Their Own Category Average
SELECT
    p.product_id,
    p.product_name,
    ca.category_name,
    p.price,
    (
        SELECT ROUND(AVG(p2.price), 2)
          FROM Products p2
         WHERE p2.category_id = p.category_id
    ) AS category_avg_price
  FROM Products p
 INNER JOIN Categories ca
    ON p.category_id = ca.category_id
 WHERE p.price > (
       SELECT AVG(p2.price)
         FROM Products p2
        WHERE p2.category_id = p.category_id
 )
 ORDER BY ca.category_name, p.price DESC;
