-- ============================================================================
-- Project: E-Commerce Sales and Order Analytics System
-- File:    views_indexes.sql
-- Engine:  MySQL 8.0+
-- Purpose: Creates performance indexes for analytical and transactional queries
--          and reusable SQL Views for reporting dashboards.
-- ============================================================================

USE ecommerce_analytics;

-- ============================================================================
-- SECTION 1: INDEXES FOR QUERY OPTIMIZATION
-- Note: Primary keys, UNIQUE constraints, and FOREIGN KEYs already create
--       single-column indexes; these composite indexes optimize reporting.
-- ============================================================================

-- Speeds up time-series revenue queries filtered by order_status
CREATE INDEX idx_orders_date_status
    ON Orders (order_date, order_status);

-- Speeds up customer order history and repeat-purchase lookups
CREATE INDEX idx_orders_customer_date
    ON Orders (customer_id, order_date);

-- Covering index for product sales aggregation
CREATE INDEX idx_order_items_product_metrics
    ON Order_Items (product_id, quantity, unit_price);

-- Speeds up payment reconciliation by status and payment method
CREATE INDEX idx_payments_status_method
    ON Payments (payment_status, payment_method);

-- Speeds up SLA / delayed delivery monitoring
CREATE INDEX idx_deliveries_status_dates
    ON Deliveries (delivery_status, expected_delivery_date, actual_delivery_date);

-- Speeds up storefront catalog filtering by category, active flag, and price
CREATE INDEX idx_products_cat_active_price
    ON Products (category_id, is_active, price);

-- Speeds up product rating aggregations
CREATE INDEX idx_reviews_product_rating
    ON Reviews (product_id, rating);

-- ============================================================================
-- SECTION 2: REPORTING VIEWS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- View 1: Product Sales Summary
-- Shows units sold, gross revenue, distinct order count, average rating,
-- and current inventory per product (excluding Cancelled and Returned orders).
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_product_sales_summary AS
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    s.seller_name,
    p.price AS current_price,
    p.stock_quantity,
    COALESCE(SUM(CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN oi.quantity
        ELSE 0
    END), 0) AS total_units_sold,
    COALESCE(SUM(CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN oi.quantity * oi.unit_price
        ELSE 0
    END), 0.00) AS gross_revenue,
    COUNT(DISTINCT CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.order_id
    END) AS completed_order_count,
    ROUND(AVG(r.rating), 2) AS avg_rating,
    COUNT(DISTINCT r.review_id) AS review_count
FROM Products p
INNER JOIN Categories c
    ON p.category_id = c.category_id
INNER JOIN Sellers s
    ON p.seller_id = s.seller_id
LEFT JOIN Order_Items oi
    ON p.product_id = oi.product_id
LEFT JOIN Orders o
    ON oi.order_id = o.order_id
LEFT JOIN Reviews r
    ON p.product_id = r.product_id
GROUP BY
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    s.seller_name,
    p.price,
    p.stock_quantity;

-- ----------------------------------------------------------------------------
-- View 2: Customer Lifetime Value (CLV) & Segmentation
-- Summarizes total valid orders, net spending, AOV, and customer tier.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_customer_lifetime_value AS
SELECT
    cu.customer_id,
    CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
    cu.email,
    cu.city,
    cu.state,
    cu.account_status,
    COUNT(CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.order_id
    END) AS valid_orders,
    COALESCE(SUM(CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.total_amount - o.discount_amount
        ELSE 0
    END), 0.00) AS total_net_spent,
    ROUND(COALESCE(AVG(CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.total_amount - o.discount_amount
    END), 0.00), 2) AS avg_order_value,
    MIN(o.order_date) AS first_order_date,
    MAX(o.order_date) AS last_order_date,
    CASE
        WHEN COALESCE(SUM(CASE WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.total_amount - o.discount_amount ELSE 0 END), 0) >= 800 THEN 'VIP'
        WHEN COALESCE(SUM(CASE WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.total_amount - o.discount_amount ELSE 0 END), 0) >= 400 THEN 'Gold'
        WHEN COUNT(CASE WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.order_id END) >= 1 THEN 'Standard'
        ELSE 'Prospect (No Orders)'
    END AS customer_tier
FROM Customers cu
LEFT JOIN Orders o
    ON cu.customer_id = o.customer_id
GROUP BY
    cu.customer_id,
    cu.first_name,
    cu.last_name,
    cu.email,
    cu.city,
    cu.state,
    cu.account_status;

-- ----------------------------------------------------------------------------
-- View 3: Monthly Sales Summary
-- Aggregates monthly order counts, gross revenue, discounts, and net revenue.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_monthly_sales_summary AS
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
    YEAR(o.order_date) AS sales_year,
    MONTH(o.order_date) AS month_number,
    COUNT(o.order_id) AS total_orders,
    SUM(o.total_amount) AS gross_revenue,
    SUM(o.discount_amount) AS total_discounts,
    SUM(o.total_amount - o.discount_amount) AS net_revenue,
    ROUND(AVG(o.total_amount - o.discount_amount), 2) AS avg_order_value
FROM Orders o
WHERE o.order_status NOT IN ('Cancelled', 'Returned')
GROUP BY
    DATE_FORMAT(o.order_date, '%Y-%m'),
    YEAR(o.order_date),
    MONTH(o.order_date);

-- ----------------------------------------------------------------------------
-- View 4: Seller Performance Summary
-- Evaluates seller revenue, units sold, order reach, and product ratings.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_seller_performance AS
SELECT
    s.seller_id,
    s.seller_name,
    s.city,
    s.rating AS seller_profile_rating,
    COUNT(DISTINCT p.product_id) AS catalog_products,
    COUNT(DISTINCT CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.order_id
    END) AS fulfilled_orders,
    COALESCE(SUM(CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN oi.quantity
        ELSE 0
    END), 0) AS total_units_sold,
    COALESCE(SUM(CASE
        WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN oi.quantity * oi.unit_price
        ELSE 0
    END), 0.00) AS total_revenue
FROM Sellers s
LEFT JOIN Products p
    ON s.seller_id = p.seller_id
LEFT JOIN Order_Items oi
    ON p.product_id = oi.product_id
LEFT JOIN Orders o
    ON oi.order_id = o.order_id
GROUP BY
    s.seller_id,
    s.seller_name,
    s.city,
    s.rating;

-- ----------------------------------------------------------------------------
-- View 5: Delayed Deliveries Monitor
-- Identifies shipments delivered past SLA or currently overdue/delayed.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_delayed_deliveries AS
SELECT
    d.delivery_id,
    o.order_id,
    CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
    o.shipping_city,
    d.courier_partner,
    d.tracking_number,
    d.delivery_status,
    d.expected_delivery_date,
    d.actual_delivery_date,
    CASE
        WHEN d.actual_delivery_date IS NOT NULL
            THEN DATEDIFF(d.actual_delivery_date, d.expected_delivery_date)
        ELSE DATEDIFF(CURDATE(), d.expected_delivery_date)
    END AS days_delayed
FROM Deliveries d
INNER JOIN Orders o
    ON d.order_id = o.order_id
INNER JOIN Customers cu
    ON o.customer_id = cu.customer_id
WHERE d.delivery_status = 'Delayed'
   OR (d.actual_delivery_date IS NOT NULL AND d.actual_delivery_date > d.expected_delivery_date)
   OR (d.actual_delivery_date IS NULL
       AND d.delivery_status NOT IN ('Delivered', 'Cancelled')
       AND d.expected_delivery_date < CURDATE());
