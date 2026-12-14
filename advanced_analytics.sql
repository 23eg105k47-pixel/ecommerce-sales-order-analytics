-- ============================================================================
-- Project: E-Commerce Sales and Order Analytics System
-- File:    advanced_analytics.sql
-- Engine:  MySQL 8.0+
-- Purpose: Solves all 12 real-world e-commerce business questions using CTEs,
--          Window Functions (RANK, DENSE_RANK, ROW_NUMBER, LAG), and
--          multi-table aggregations.
-- ============================================================================

USE ecommerce_analytics;

-- ----------------------------------------------------------------------------
-- Query 1: Top 10 Best-Selling Products (by Units Sold & Gross Revenue)
-- Uses CTE + DENSE_RANK() window function.
-- ----------------------------------------------------------------------------
WITH ProductSales AS (
    SELECT
        p.product_id,
        p.sku,
        p.product_name,
        c.category_name,
        SUM(oi.quantity) AS total_units_sold,
        SUM(oi.quantity * oi.unit_price) AS gross_revenue,
        COUNT(DISTINCT o.order_id) AS order_count
      FROM Order_Items oi
     INNER JOIN Orders o
        ON oi.order_id = o.order_id
     INNER JOIN Products p
        ON oi.product_id = p.product_id
     INNER JOIN Categories c
        ON p.category_id = c.category_id
     WHERE o.order_status NOT IN ('Cancelled', 'Returned')
     GROUP BY p.product_id, p.sku, p.product_name, c.category_name
)
SELECT
    DENSE_RANK() OVER (ORDER BY total_units_sold DESC, gross_revenue DESC) AS sales_rank,
    product_id,
    sku,
    product_name,
    category_name,
    total_units_sold,
    order_count,
    gross_revenue
  FROM ProductSales
 ORDER BY sales_rank ASC, gross_revenue DESC
 LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 2: Calculate Total Revenue Breakdown
-- Reports gross sales, discounts, net revenue, and refunded/cancelled totals.
-- ----------------------------------------------------------------------------
SELECT
    COUNT(CASE WHEN order_status NOT IN ('Cancelled', 'Returned') THEN 1 END) AS valid_orders,
    SUM(CASE WHEN order_status NOT IN ('Cancelled', 'Returned') THEN total_amount ELSE 0 END) AS gross_revenue,
    SUM(CASE WHEN order_status NOT IN ('Cancelled', 'Returned') THEN discount_amount ELSE 0 END) AS total_discounts,
    SUM(CASE WHEN order_status NOT IN ('Cancelled', 'Returned') THEN total_amount - discount_amount ELSE 0 END) AS net_revenue,
    SUM(CASE WHEN order_status IN ('Cancelled', 'Returned') THEN total_amount - discount_amount ELSE 0 END) AS cancelled_or_returned_value
  FROM Orders;

-- ----------------------------------------------------------------------------
-- Query 3A: Yearly Sales Summary
-- ----------------------------------------------------------------------------
SELECT
    YEAR(order_date) AS sales_year,
    COUNT(order_id) AS total_orders,
    SUM(total_amount) AS gross_sales,
    SUM(discount_amount) AS total_discounts,
    SUM(total_amount - discount_amount) AS net_revenue,
    ROUND(AVG(total_amount - discount_amount), 2) AS avg_order_value
  FROM Orders
 WHERE order_status NOT IN ('Cancelled', 'Returned')
 GROUP BY YEAR(order_date)
 ORDER BY sales_year ASC;

-- ----------------------------------------------------------------------------
-- Query 3B: Monthly Sales Summary
-- ----------------------------------------------------------------------------
SELECT
    DATE_FORMAT(order_date, '%Y-%m') AS sales_month,
    COUNT(order_id) AS total_orders,
    SUM(total_amount) AS gross_sales,
    SUM(discount_amount) AS total_discounts,
    SUM(total_amount - discount_amount) AS net_revenue
  FROM Orders
 WHERE order_status NOT IN ('Cancelled', 'Returned')
 GROUP BY DATE_FORMAT(order_date, '%Y-%m')
 ORDER BY sales_month ASC;

-- ----------------------------------------------------------------------------
-- Query 4: Identify the Highest-Spending Customers (Top 10)
-- Uses CTE + RANK() and ROW_NUMBER().
-- ----------------------------------------------------------------------------
WITH CustomerSpending AS (
    SELECT
        cu.customer_id,
        CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
        cu.city,
        cu.state,
        COUNT(o.order_id) AS total_orders,
        SUM(o.total_amount - o.discount_amount) AS total_net_spent,
        ROUND(AVG(o.total_amount - o.discount_amount), 2) AS avg_order_value
      FROM Customers cu
     INNER JOIN Orders o
        ON cu.customer_id = o.customer_id
     WHERE o.order_status NOT IN ('Cancelled', 'Returned')
     GROUP BY cu.customer_id, cu.first_name, cu.last_name, cu.city, cu.state
)
SELECT
    RANK() OVER (ORDER BY total_net_spent DESC) AS spending_rank,
    ROW_NUMBER() OVER (ORDER BY total_net_spent DESC, total_orders DESC) AS row_num,
    customer_id,
    customer_name,
    city,
    state,
    total_orders,
    total_net_spent,
    avg_order_value
  FROM CustomerSpending
 ORDER BY spending_rank ASC, total_orders DESC
 LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 5: Find Products That Have Never Been Purchased
-- ----------------------------------------------------------------------------
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    s.seller_name,
    p.price,
    p.stock_quantity
  FROM Products p
 INNER JOIN Categories c
    ON p.category_id = c.category_id
 INNER JOIN Sellers s
    ON p.seller_id = s.seller_id
  LEFT JOIN Order_Items oi
    ON p.product_id = oi.product_id
 WHERE oi.order_item_id IS NULL
 ORDER BY p.product_id;

-- ----------------------------------------------------------------------------
-- Query 6: Identify Customers Who Have Not Placed Any Orders
-- ----------------------------------------------------------------------------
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
 ORDER BY cu.signup_date ASC;

-- ----------------------------------------------------------------------------
-- Query 7: Calculate Average Order Value (AOV) Overall & by Payment Method
-- ----------------------------------------------------------------------------
SELECT
    py.payment_method,
    COUNT(o.order_id) AS completed_orders,
    SUM(o.total_amount - o.discount_amount) AS net_revenue,
    ROUND(AVG(o.total_amount - o.discount_amount), 2) AS avg_order_value
  FROM Orders o
 INNER JOIN Payments py
    ON o.order_id = py.order_id
 WHERE o.order_status NOT IN ('Cancelled', 'Returned')
   AND py.payment_status IN ('Completed', 'Pending')
 GROUP BY py.payment_method
 ORDER BY avg_order_value DESC;

-- ----------------------------------------------------------------------------
-- Query 8: Most Popular Product Categories (Revenue, Units, and Share %)
-- Uses window SUM() OVER () to compute category revenue share.
-- ----------------------------------------------------------------------------
WITH CategoryMetrics AS (
    SELECT
        c.category_id,
        c.category_name,
        COUNT(DISTINCT o.order_id) AS order_count,
        SUM(oi.quantity) AS total_units_sold,
        SUM(oi.quantity * oi.unit_price) AS category_revenue
      FROM Categories c
     INNER JOIN Products p
        ON c.category_id = p.category_id
     INNER JOIN Order_Items oi
        ON p.product_id = oi.product_id
     INNER JOIN Orders o
        ON oi.order_id = o.order_id
     WHERE o.order_status NOT IN ('Cancelled', 'Returned')
     GROUP BY c.category_id, c.category_name
)
SELECT
    RANK() OVER (ORDER BY category_revenue DESC) AS revenue_rank,
    category_name,
    order_count,
    total_units_sold,
    category_revenue,
    ROUND(category_revenue * 100.0 / SUM(category_revenue) OVER (), 2) AS revenue_share_pct
  FROM CategoryMetrics
 ORDER BY revenue_rank ASC;

-- ----------------------------------------------------------------------------
-- Query 9: Rank Sellers Based on Revenue
-- Demonstrates RANK(), DENSE_RANK(), and ROW_NUMBER() side by side.
-- ----------------------------------------------------------------------------
WITH SellerRevenue AS (
    SELECT
        s.seller_id,
        s.seller_name,
        s.city,
        s.rating,
        COUNT(DISTINCT o.order_id) AS orders_fulfilled,
        COALESCE(SUM(oi.quantity), 0) AS units_sold,
        COALESCE(SUM(oi.quantity * oi.unit_price), 0.00) AS total_revenue
      FROM Sellers s
      LEFT JOIN Products p
        ON s.seller_id = p.seller_id
      LEFT JOIN Order_Items oi
        ON p.product_id = oi.product_id
      LEFT JOIN Orders o
        ON oi.order_id = o.order_id
       AND o.order_status NOT IN ('Cancelled', 'Returned')
     GROUP BY s.seller_id, s.seller_name, s.city, s.rating
)
SELECT
    RANK() OVER (ORDER BY total_revenue DESC) AS revenue_rank,
    DENSE_RANK() OVER (ORDER BY total_revenue DESC) AS dense_rev_rank,
    ROW_NUMBER() OVER (ORDER BY total_revenue DESC, seller_id ASC) AS row_num,
    seller_name,
    city,
    rating,
    orders_fulfilled,
    units_sold,
    total_revenue
  FROM SellerRevenue
 ORDER BY row_num ASC;

-- ----------------------------------------------------------------------------
-- Query 10: Identify Delayed Deliveries & SLA Breach Severity
-- ----------------------------------------------------------------------------
SELECT
    d.delivery_id,
    o.order_id,
    CONCAT(cu.first_name, ' ', cu.last_name) AS customer_name,
    o.shipping_city,
    d.courier_partner,
    d.tracking_number,
    d.expected_delivery_date,
    d.actual_delivery_date,
    d.delivery_status,
    CASE
        WHEN d.actual_delivery_date IS NOT NULL
            THEN DATEDIFF(d.actual_delivery_date, d.expected_delivery_date)
        ELSE DATEDIFF(CURDATE(), d.expected_delivery_date)
    END AS days_delayed,
    CASE
        WHEN d.delivery_status = 'Delayed' THEN 'Active Delay Alert'
        WHEN d.actual_delivery_date IS NULL THEN 'Overdue In-Transit'
        WHEN DATEDIFF(d.actual_delivery_date, d.expected_delivery_date) >= 4 THEN 'Severe SLA Breach (4+ Days)'
        ELSE 'Minor Delay (1-3 Days)'
    END AS delay_category
  FROM Deliveries d
 INNER JOIN Orders o
    ON d.order_id = o.order_id
 INNER JOIN Customers cu
    ON o.customer_id = cu.customer_id
 WHERE d.delivery_status = 'Delayed'
    OR (d.actual_delivery_date IS NOT NULL AND d.actual_delivery_date > d.expected_delivery_date)
    OR (d.actual_delivery_date IS NULL
        AND d.delivery_status NOT IN ('Delivered', 'Cancelled')
        AND d.expected_delivery_date < CURDATE())
 ORDER BY days_delayed DESC, d.expected_delivery_date ASC;

-- ----------------------------------------------------------------------------
-- Query 11: Calculate Customer Repeat Purchase Rate
-- Computes repeat buyers (2+ valid orders) as a percentage of active buyers
-- and total registered customers.
-- ----------------------------------------------------------------------------
WITH CustomerOrderCounts AS (
    SELECT
        cu.customer_id,
        COUNT(CASE
            WHEN o.order_status NOT IN ('Cancelled', 'Returned') THEN o.order_id
        END) AS valid_order_count
      FROM Customers cu
      LEFT JOIN Orders o
        ON cu.customer_id = o.customer_id
     GROUP BY cu.customer_id
)
SELECT
    COUNT(*) AS total_registered_customers,
    SUM(CASE WHEN valid_order_count >= 1 THEN 1 ELSE 0 END) AS active_buyers,
    SUM(CASE WHEN valid_order_count >= 2 THEN 1 ELSE 0 END) AS repeat_buyers,
    SUM(CASE WHEN valid_order_count = 1 THEN 1 ELSE 0 END) AS one_time_buyers,
    SUM(CASE WHEN valid_order_count = 0 THEN 1 ELSE 0 END) AS non_buyers,
    ROUND(
        SUM(CASE WHEN valid_order_count >= 2 THEN 1 ELSE 0 END) * 100.0
        / NULLIF(SUM(CASE WHEN valid_order_count >= 1 THEN 1 ELSE 0 END), 0),
        2
    ) AS repeat_purchase_rate_pct
  FROM CustomerOrderCounts;

-- ----------------------------------------------------------------------------
-- Query 12: Monthly Sales Growth (Month-over-Month % Change)
-- Uses CTE + LAG() window function to compare each month against the prior month.
-- ----------------------------------------------------------------------------
WITH MonthlyRevenue AS (
    SELECT
        DATE_FORMAT(order_date, '%Y-%m') AS sales_month,
        COUNT(order_id) AS order_count,
        SUM(total_amount - discount_amount) AS net_revenue
      FROM Orders
     WHERE order_status NOT IN ('Cancelled', 'Returned')
     GROUP BY DATE_FORMAT(order_date, '%Y-%m')
)
SELECT
    sales_month,
    order_count,
    net_revenue,
    LAG(net_revenue) OVER (ORDER BY sales_month) AS prev_month_revenue,
    (net_revenue - LAG(net_revenue) OVER (ORDER BY sales_month)) AS revenue_change,
    ROUND(
        (net_revenue - LAG(net_revenue) OVER (ORDER BY sales_month)) * 100.0
        / NULLIF(LAG(net_revenue) OVER (ORDER BY sales_month), 0),
        2
    ) AS mom_growth_pct
  FROM MonthlyRevenue
 ORDER BY sales_month ASC;
