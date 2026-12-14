# E-Commerce Sales and Order Analytics System (MySQL 8.0)

A complete, portfolio-ready relational database and SQL analytics project built for **MySQL 8.0+**. The system models an end-to-end online marketplace covering customers, product catalog, categories, sellers, orders, line items, payments, deliveries, and product reviews—demonstrating SQL skills from foundational DDL/DML to window functions, CTEs, triggers, stored procedures, and ACID transactions.

---

## 1. Project Objective

Design and implement a normalized (**3NF**) relational database for an e-commerce platform that:
1. Enforces strong data integrity using primary keys, foreign keys, `UNIQUE`, `CHECK`, `NOT NULL`, and `DEFAULT` constraints.
2. Automates operational workflows (stock validation, inventory deduction, order total synchronization, and cancellation restocking) via triggers and stored procedures.
3. Answers real-world business intelligence questions such as revenue growth, customer lifetime value, repeat purchase rate, seller rankings, category performance, and delivery SLA breaches.

---

## 2. Database Schema & Relationships

The database `ecommerce_analytics` consists of **9 normalized tables**:

| Table | Purpose | Key Relationships |
| :--- | :--- | :--- |
| `Categories` | Product taxonomy (8 categories) | Referenced by `Products.category_id` |
| `Sellers` | Marketplace vendors (10 sellers) | Referenced by `Products.seller_id` |
| `Customers` | Registered buyer profiles (50 customers) | Referenced by `Orders.customer_id`, `Reviews.customer_id` |
| `Products` | Product catalog & live stock (30 products) | FK to `Categories` & `Sellers`; referenced by `Order_Items`, `Reviews` |
| `Orders` | Order headers, totals, discounts, status (100 orders) | FK to `Customers` |
| `Order_Items` | Line items resolving M:N `Orders`–`Products` (204 items) | FK to `Orders` (`ON DELETE CASCADE`) & `Products` |
| `Payments` | Payment method, status, and net paid amount (100 rows) | 1:1 FK to `Orders` (`UNIQUE(order_id)`) |
| `Deliveries` | Courier tracking, expected vs. actual dates (100 rows) | 1:1 FK to `Orders` (`UNIQUE(order_id)`) |
| `Reviews` | Verified customer ratings (1–5) & comments (40 rows) | FK to `Products` & `Customers` (`UNIQUE(product_id, customer_id)`) |

### Entity-Relationship Diagram

```mermaid
erDiagram
    Categories ||--o{ Products : contains
    Sellers ||--o{ Products : lists
    Customers ||--o{ Orders : places
    Customers ||--o{ Reviews : writes
    Products ||--o{ Reviews : receives
    Orders ||--|{ Order_Items : includes
    Products ||--o{ Order_Items : ordered_in
    Orders ||--|| Payments : settled_by
    Orders ||--|| Deliveries : fulfilled_by
```

---

## 3. Project Structure

| File | Description |
| :--- | :--- |
| `database_schema.sql` | Creates `ecommerce_analytics` and all 9 InnoDB tables with PKs, FKs, and `CHECK` constraints. |
| `sample_data.sql` | Populates 8 categories, 10 sellers, 50 customers, 30 products, 100 orders (2024–2026), 204 order items, 100 payments, 100 deliveries, and 40 reviews. |
| `views_indexes.sql` | Creates 7 composite reporting indexes and 5 analytical views (`vw_product_sales_summary`, `vw_customer_lifetime_value`, `vw_monthly_sales_summary`, `vw_seller_performance`, `vw_delayed_deliveries`). |
| `stored_procedures_triggers.sql` | Implements 4 operational triggers (`BEFORE/AFTER INSERT/DELETE` on `Order_Items`, `AFTER UPDATE` on `Orders`) and 4 stored procedures (`sp_place_single_item_order`, `sp_get_customer_order_history`, `sp_restock_product`, `sp_get_sales_by_date_range`). |
| `basic_queries.sql` | Demonstrates DDL, DML (`INSERT`, `UPDATE`, `DELETE`), DQL (`SELECT`, `DISTINCT`, `WHERE`, `ORDER BY`, `GROUP BY`, `HAVING`), aggregates, and `CASE` statements. |
| `joins_subqueries.sql` | Demonstrates `INNER JOIN`, `LEFT JOIN`, `RIGHT JOIN`, scalar subqueries, `NOT EXISTS`, `NOT IN`, and correlated subqueries. |
| `advanced_analytics.sql` | Solves all 12 business queries using CTEs and MySQL 8.0 window functions (`RANK`, `DENSE_RANK`, `ROW_NUMBER`, `LAG`, `SUM() OVER`). |
| `transactions.sql` | Demonstrates ACID transactions with `START TRANSACTION`, `COMMIT`, `ROLLBACK`, `SAVEPOINT`, and `ROLLBACK TO SAVEPOINT`. |
| `README.md` | Project documentation, schema overview, execution steps, and query highlights. |

---

## 4. SQL Concepts Demonstrated

- **DDL & Constraints:** `CREATE DATABASE`, `CREATE TABLE`, `DROP`, `PRIMARY KEY`, `FOREIGN KEY` (`ON UPDATE CASCADE`, `ON DELETE RESTRICT/CASCADE`), `UNIQUE`, `NOT NULL`, `DEFAULT`, `CHECK`.
- **DML & DQL:** `INSERT`, `UPDATE`, `DELETE`, `SELECT`, `DISTINCT`, `WHERE`, `ORDER BY`, `GROUP BY`, `HAVING`.
- **Aggregations & Conditional Logic:** `COUNT`, `SUM`, `AVG`, `MIN`, `MAX`, `CASE WHEN ... THEN ... END`.
- **Joins & Subqueries:** `INNER JOIN`, `LEFT JOIN`, `RIGHT JOIN`, scalar subqueries, `NOT EXISTS`, `NOT IN`, correlated subqueries.
- **Database Programmability:** Views (`CREATE OR REPLACE VIEW`), Composite Indexes (`CREATE INDEX`), Stored Procedures (with `IN`/`OUT` parameters, `SIGNAL SQLSTATE`, and `EXIT HANDLER`), Triggers.
- **Advanced Analytics (MySQL 8.0):** Common Table Expressions (`WITH ... AS`), Window Functions (`RANK()`, `DENSE_RANK()`, `ROW_NUMBER()`, `LAG()`, `SUM() OVER ()`).
- **Transaction Control:** `START TRANSACTION`, `COMMIT`, `ROLLBACK`, `SAVEPOINT`, `ROLLBACK TO SAVEPOINT`.

---

## 5. Key Business Queries & Expected Insights

1. **Top 10 Best-Selling Products** — Ranks products by total units sold and gross revenue using a CTE and `DENSE_RANK()`.
2. **Total Revenue Breakdown** — Separates valid gross sales, promotional discounts, net revenue, and cancelled/returned order values.
3. **Monthly & Yearly Sales** — Tracks revenue trends across 2024, 2025, and 2026.
4. **Highest-Spending Customers** — Ranks customers by lifetime net spend and average order value (e.g., *Liam Anderson* at **\$1,918.00** across 7 valid orders, *Emma Martinez* at **\$1,610.00** across 6 valid orders).
5. **Never-Purchased Products** — Identifies 3 slow-moving catalog items (`SKU-EL-106`, `SKU-FA-205`, `SKU-GG-804`) via `LEFT JOIN` / `NOT EXISTS`.
6. **Customers Without Orders** — Identifies 5 registered prospects (`customer_id` 46–50) who have not yet converted.
7. **Average Order Value (AOV)** — Breaks down AOV by payment method across completed orders.
8. **Most Popular Categories** — Computes category revenue, unit volume, and percentage share via `SUM() OVER ()`.
9. **Seller Revenue Rankings** — Compares `RANK()`, `DENSE_RANK()`, and `ROW_NUMBER()` across all 10 sellers.
10. **Delayed Deliveries & SLA Breaches** — Flags 12 delayed or overdue shipments using `DATEDIFF()` and `CASE` severity tiers.
11. **Customer Repeat Purchase Rate** — Computes repeat buyers (`29` of `45` active buyers = **64.44%** repeat purchase rate).
12. **Monthly Sales Growth (MoM %)** — Uses `LAG(net_revenue) OVER (ORDER BY sales_month)` to calculate month-over-month revenue change and percentage growth.

### Illustrative Output Snippets (from `sample_data.sql`)

**Customer Repeat Purchase Rate (`advanced_analytics.sql` – Query 11):**

| total_registered_customers | active_buyers | repeat_buyers | one_time_buyers | non_buyers | repeat_purchase_rate_pct |
| :---: | :---: | :---: | :---: | :---: | :---: |
| 50 | 45 | 29 | 16 | 5 | 64.44 |

**Top 5 Highest-Spending Customers (`advanced_analytics.sql` – Query 4):**

| spending_rank | customer_id | customer_name | total_orders | total_net_spent |
| :---: | :---: | :--- | :---: | :---: |
| 1 | 1 | Liam Anderson | 7 | 1918.00 |
| 2 | 2 | Emma Martinez | 6 | 1610.00 |
| 3 | 3 | Noah Thompson | 5 | 1330.00 |
| 4 | 4 | Olivia Garcia | 5 | 1289.00 |
| 5 | 6 | Ava Clark | 5 | 1192.00 |

---

## 6. How to Execute the Project

Execute the scripts in the exact order below using **MySQL 8.0+** (MySQL CLI, MySQL Workbench, or DBeaver):

```bash
# 1. Create database and schema
mysql -u root -p < database_schema.sql

# 2. Load sample dataset (load BEFORE triggers to preserve historical stock)
mysql -u root -p < sample_data.sql

# 3. Create indexes and analytical views
mysql -u root -p < views_indexes.sql

# 4. Create stored procedures and triggers
mysql -u root -p < stored_procedures_triggers.sql

# 5. Run query and transaction scripts
mysql -u root -p < basic_queries.sql
mysql -u root -p < joins_subqueries.sql
mysql -u root -p < advanced_analytics.sql
mysql -u root -p < transactions.sql
```

> [!IMPORTANT]
> Run `sample_data.sql` **before** `stored_procedures_triggers.sql` so historical sample orders load cleanly without triggering duplicate stock deductions.

---

## 7. Project Outcomes

- Built an end-to-end **3NF** e-commerce analytical database in MySQL 8.0 with strict referential integrity.
- Automated inventory control and order total reconciliation through database triggers and transactional stored procedures.
- Delivered 12 executive-level analytics queries covering revenue growth, cohort retention, seller leaderboards, and logistics SLA compliance.
