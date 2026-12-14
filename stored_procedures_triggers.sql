-- ============================================================================
-- Project: E-Commerce Sales and Order Analytics System
-- File:    stored_procedures_triggers.sql
-- Engine:  MySQL 8.0+
-- Purpose: Defines automated database triggers (stock validation, inventory
--          deduction, order total synchronization, cancellation restocking)
--          and reusable stored procedures for operational workflows.
-- Note:    Execute after database_schema.sql and sample_data.sql.
-- ============================================================================

USE ecommerce_analytics;

DELIMITER $$

-- ============================================================================
-- SECTION 1: TRIGGERS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Trigger 1: Validate Product Status & Stock Before Inserting Order Item
-- Prevents ordering inactive products or exceeding available stock.
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_before_order_item_insert$$
CREATE TRIGGER trg_before_order_item_insert
BEFORE INSERT ON Order_Items
FOR EACH ROW
BEGIN
    DECLARE v_stock INT;
    DECLARE v_active BOOLEAN;

    SELECT stock_quantity, is_active
      INTO v_stock, v_active
      FROM Products
     WHERE product_id = NEW.product_id;

    IF v_active IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid product_id: product does not exist.';
    END IF;

    IF v_active = FALSE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order rejected: product is currently inactive.';
    END IF;

    IF v_stock < NEW.quantity THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order rejected: insufficient product stock available.';
    END IF;
END$$

-- ----------------------------------------------------------------------------
-- Trigger 2: Deduct Inventory & Sync Order Total After Inserting Order Item
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_after_order_item_insert$$
CREATE TRIGGER trg_after_order_item_insert
AFTER INSERT ON Order_Items
FOR EACH ROW
BEGIN
    -- Deduct sold quantity from product inventory
    UPDATE Products
       SET stock_quantity = stock_quantity - NEW.quantity
     WHERE product_id = NEW.product_id;

    -- Keep Orders.total_amount synchronized with line items
    UPDATE Orders
       SET total_amount = total_amount + (NEW.quantity * NEW.unit_price)
     WHERE order_id = NEW.order_id;
END$$

-- ----------------------------------------------------------------------------
-- Trigger 3: Restore Inventory & Sync Order Total After Deleting Order Item
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_after_order_item_delete$$
CREATE TRIGGER trg_after_order_item_delete
AFTER DELETE ON Order_Items
FOR EACH ROW
BEGIN
    UPDATE Products
       SET stock_quantity = stock_quantity + OLD.quantity
     WHERE product_id = OLD.product_id;

    UPDATE Orders
       SET total_amount = GREATEST(0.00, total_amount - (OLD.quantity * OLD.unit_price))
     WHERE order_id = OLD.order_id;
END$$

-- ----------------------------------------------------------------------------
-- Trigger 4: Restock Products & Update Payment/Delivery on Order Cancellation
-- Fires when an order transitions into 'Cancelled' status.
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_after_order_status_cancel$$
CREATE TRIGGER trg_after_order_status_cancel
AFTER UPDATE ON Orders
FOR EACH ROW
BEGIN
    IF OLD.order_status <> 'Cancelled' AND NEW.order_status = 'Cancelled' THEN
        -- Restore stock for every item in the cancelled order
        UPDATE Products p
        INNER JOIN Order_Items oi
            ON p.product_id = oi.product_id
           SET p.stock_quantity = p.stock_quantity + oi.quantity
         WHERE oi.order_id = NEW.order_id;

        -- Cancel pending/in-transit delivery record
        UPDATE Deliveries
           SET delivery_status = 'Cancelled'
         WHERE order_id = NEW.order_id
           AND delivery_status <> 'Delivered';

        -- Mark completed payments as Refunded
        UPDATE Payments
           SET payment_status = 'Refunded'
         WHERE order_id = NEW.order_id
           AND payment_status = 'Completed';
    END IF;
END$$

-- ============================================================================
-- SECTION 2: STORED PROCEDURES
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Procedure 1: Place a Single-Item Order Atomically
-- Validates customer and product, creates Order, Order_Items, Payment, and
-- Delivery inside a transaction. Triggers handle stock checks and totals.
-- ----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_place_single_item_order$$
CREATE PROCEDURE sp_place_single_item_order(
    IN  p_customer_id    INT,
    IN  p_product_id     INT,
    IN  p_quantity       INT,
    IN  p_discount       DECIMAL(10, 2),
    IN  p_payment_method VARCHAR(30),
    IN  p_shipping_city  VARCHAR(80),
    OUT p_order_id       INT
)
BEGIN
    DECLARE v_customer_status VARCHAR(20);
    DECLARE v_unit_price      DECIMAL(10, 2);
    DECLARE v_gross_total     DECIMAL(12, 2);
    DECLARE v_net_amount      DECIMAL(12, 2);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_quantity <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Quantity must be greater than zero.';
    END IF;

    IF p_discount < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Discount cannot be negative.';
    END IF;

    -- Verify customer exists and is Active
    SELECT account_status
      INTO v_customer_status
      FROM Customers
     WHERE customer_id = p_customer_id;

    IF v_customer_status IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Customer does not exist.';
    END IF;

    IF v_customer_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Customer account is not Active.';
    END IF;

    -- Fetch current catalog unit price
    SELECT price
      INTO v_unit_price
      FROM Products
     WHERE product_id = p_product_id;

    IF v_unit_price IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Product does not exist.';
    END IF;

    SET v_gross_total = v_unit_price * p_quantity;
    IF p_discount > v_gross_total THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Discount cannot exceed order gross total.';
    END IF;
    SET v_net_amount = v_gross_total - p_discount;

    START TRANSACTION;

    -- total_amount starts at 0.00; trg_after_order_item_insert increments it
    INSERT INTO Orders (customer_id, order_date, total_amount, discount_amount, order_status, shipping_city)
    VALUES (p_customer_id, NOW(), 0.00, p_discount, 'Confirmed', p_shipping_city);

    SET p_order_id = LAST_INSERT_ID();

    INSERT INTO Order_Items (order_id, product_id, quantity, unit_price)
    VALUES (p_order_id, p_product_id, p_quantity, v_unit_price);

    INSERT INTO Payments (order_id, payment_method, payment_status, amount_paid, payment_date, transaction_ref)
    VALUES (
        p_order_id,
        p_payment_method,
        IF(p_payment_method = 'COD', 'Pending', 'Completed'),
        v_net_amount,
        NOW(),
        CONCAT('TXN-SP-', p_order_id, '-', DATE_FORMAT(NOW(), '%Y%m%d%H%i%s'))
    );

    INSERT INTO Deliveries (order_id, courier_partner, tracking_number, shipped_date, expected_delivery_date, delivery_status)
    VALUES (
        p_order_id,
        'FastTrack Express',
        CONCAT('TRK-SP-', p_order_id, '-', DATE_FORMAT(NOW(), '%Y%m%d')),
        NULL,
        DATE_ADD(CURDATE(), INTERVAL 4 DAY),
        'Processing'
    );

    COMMIT;
END$$

-- ----------------------------------------------------------------------------
-- Procedure 2: Get Complete Customer Order History
-- ----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_get_customer_order_history$$
CREATE PROCEDURE sp_get_customer_order_history(IN p_customer_id INT)
BEGIN
    SELECT
        o.order_id,
        o.order_date,
        o.order_status,
        p.product_name,
        c.category_name,
        oi.quantity,
        oi.unit_price,
        (oi.quantity * oi.unit_price) AS line_total,
        o.discount_amount,
        py.payment_method,
        py.payment_status,
        d.delivery_status,
        d.expected_delivery_date,
        d.actual_delivery_date
    FROM Orders o
    INNER JOIN Order_Items oi
        ON o.order_id = oi.order_id
    INNER JOIN Products p
        ON oi.product_id = p.product_id
    INNER JOIN Categories c
        ON p.category_id = c.category_id
    LEFT JOIN Payments py
        ON o.order_id = py.order_id
    LEFT JOIN Deliveries d
        ON o.order_id = d.order_id
    WHERE o.customer_id = p_customer_id
    ORDER BY o.order_date DESC, o.order_id DESC;
END$$

-- ----------------------------------------------------------------------------
-- Procedure 3: Restock Product Inventory
-- ----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_restock_product$$
CREATE PROCEDURE sp_restock_product(
    IN p_product_id INT,
    IN p_added_qty  INT
)
BEGIN
    IF p_added_qty <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Restock quantity must be positive.';
    END IF;

    UPDATE Products
       SET stock_quantity = stock_quantity + p_added_qty
     WHERE product_id = p_product_id;

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Product not found for restocking.';
    END IF;

    SELECT product_id, sku, product_name, stock_quantity AS updated_stock
      FROM Products
     WHERE product_id = p_product_id;
END$$

-- ----------------------------------------------------------------------------
-- Procedure 4: Sales Summary by Date Range
-- ----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_get_sales_by_date_range$$
CREATE PROCEDURE sp_get_sales_by_date_range(
    IN p_start_date DATE,
    IN p_end_date   DATE
)
BEGIN
    SELECT
        COUNT(o.order_id) AS total_orders,
        COALESCE(SUM(o.total_amount), 0.00) AS gross_sales,
        COALESCE(SUM(o.discount_amount), 0.00) AS total_discounts,
        COALESCE(SUM(o.total_amount - o.discount_amount), 0.00) AS net_revenue,
        ROUND(COALESCE(AVG(o.total_amount - o.discount_amount), 0.00), 2) AS avg_order_value
    FROM Orders o
    WHERE DATE(o.order_date) BETWEEN p_start_date AND p_end_date
      AND o.order_status NOT IN ('Cancelled', 'Returned');
END$$

DELIMITER ;
