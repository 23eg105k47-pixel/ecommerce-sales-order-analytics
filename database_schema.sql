-- ============================================================================
-- Project: E-Commerce Sales and Order Analytics System
-- File:    database_schema.sql
-- Engine:  MySQL 8.0+
-- Purpose: Creates the ecommerce_analytics database and all normalized (3NF)
--          tables with primary keys, foreign keys, and integrity constraints.
-- ============================================================================

DROP DATABASE IF EXISTS ecommerce_analytics;
CREATE DATABASE ecommerce_analytics
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE ecommerce_analytics;

-- ----------------------------------------------------------------------------
-- 1. Categories Table
-- Stores top-level product categories.
-- ----------------------------------------------------------------------------
CREATE TABLE Categories (
    category_id   INT AUTO_INCREMENT,
    category_name VARCHAR(80)  NOT NULL,
    description   VARCHAR(255) NULL,
    created_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_categories PRIMARY KEY (category_id),
    CONSTRAINT uq_categories_name UNIQUE (category_name)
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 2. Sellers Table
-- Stores marketplace vendors/merchants.
-- ----------------------------------------------------------------------------
CREATE TABLE Sellers (
    seller_id   INT AUTO_INCREMENT,
    seller_name VARCHAR(120)  NOT NULL,
    email       VARCHAR(150)  NOT NULL,
    phone       VARCHAR(20)   NOT NULL,
    city        VARCHAR(80)   NOT NULL,
    rating      DECIMAL(3, 2) NOT NULL DEFAULT 4.00,
    joined_date DATE          NOT NULL,

    CONSTRAINT pk_sellers PRIMARY KEY (seller_id),
    CONSTRAINT uq_sellers_email UNIQUE (email),
    CONSTRAINT uq_sellers_phone UNIQUE (phone),
    CONSTRAINT chk_sellers_rating CHECK (rating BETWEEN 1.00 AND 5.00),
    CONSTRAINT chk_sellers_email CHECK (email LIKE '%@%.%')
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 3. Customers Table
-- Stores registered customer profiles and geographic location.
-- ----------------------------------------------------------------------------
CREATE TABLE Customers (
    customer_id    INT AUTO_INCREMENT,
    first_name     VARCHAR(60)  NOT NULL,
    last_name      VARCHAR(60)  NOT NULL,
    email          VARCHAR(150) NOT NULL,
    phone          VARCHAR(20)  NOT NULL,
    city           VARCHAR(80)  NOT NULL,
    state          VARCHAR(80)  NOT NULL,
    signup_date    DATE         NOT NULL,
    account_status VARCHAR(20)  NOT NULL DEFAULT 'Active',

    CONSTRAINT pk_customers PRIMARY KEY (customer_id),
    CONSTRAINT uq_customers_email UNIQUE (email),
    CONSTRAINT uq_customers_phone UNIQUE (phone),
    CONSTRAINT chk_customers_email CHECK (email LIKE '%@%.%'),
    CONSTRAINT chk_customers_status CHECK (
        account_status IN ('Active', 'Inactive', 'Suspended')
    )
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 4. Products Table
-- Stores catalog items linked to Categories and Sellers.
-- ----------------------------------------------------------------------------
CREATE TABLE Products (
    product_id     INT AUTO_INCREMENT,
    product_name   VARCHAR(150)   NOT NULL,
    category_id    INT            NOT NULL,
    seller_id      INT            NOT NULL,
    sku            VARCHAR(40)    NOT NULL,
    price          DECIMAL(10, 2) NOT NULL,
    stock_quantity INT            NOT NULL DEFAULT 0,
    is_active      BOOLEAN        NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_products PRIMARY KEY (product_id),
    CONSTRAINT uq_products_sku UNIQUE (sku),
    CONSTRAINT chk_products_price CHECK (price > 0),
    CONSTRAINT chk_products_stock CHECK (stock_quantity >= 0),
    CONSTRAINT fk_products_category
        FOREIGN KEY (category_id) REFERENCES Categories(category_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_products_seller
        FOREIGN KEY (seller_id) REFERENCES Sellers(seller_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 5. Orders Table
-- Stores customer order headers. total_amount represents gross item total;
-- net payable equals total_amount - discount_amount.
-- ----------------------------------------------------------------------------
CREATE TABLE Orders (
    order_id        INT AUTO_INCREMENT,
    customer_id     INT            NOT NULL,
    order_date      DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_amount    DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
    discount_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    order_status    VARCHAR(30)    NOT NULL DEFAULT 'Pending',
    shipping_city   VARCHAR(80)    NOT NULL,

    CONSTRAINT pk_orders PRIMARY KEY (order_id),
    CONSTRAINT chk_orders_total CHECK (total_amount >= 0),
    CONSTRAINT chk_orders_discount CHECK (discount_amount >= 0),
    CONSTRAINT chk_orders_status CHECK (
        order_status IN ('Pending', 'Confirmed', 'Shipped', 'Delivered', 'Cancelled', 'Returned')
    ),
    CONSTRAINT fk_orders_customer
        FOREIGN KEY (customer_id) REFERENCES Customers(customer_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 6. Order_Items Table
-- Line items resolving the M:N relationship between Orders and Products.
-- ----------------------------------------------------------------------------
CREATE TABLE Order_Items (
    order_item_id INT AUTO_INCREMENT,
    order_id      INT            NOT NULL,
    product_id    INT            NOT NULL,
    quantity      INT            NOT NULL,
    unit_price    DECIMAL(10, 2) NOT NULL,

    CONSTRAINT pk_order_items PRIMARY KEY (order_item_id),
    CONSTRAINT uq_order_items_order_product UNIQUE (order_id, product_id),
    CONSTRAINT chk_order_items_qty CHECK (quantity > 0),
    CONSTRAINT chk_order_items_price CHECK (unit_price > 0),
    CONSTRAINT fk_order_items_order
        FOREIGN KEY (order_id) REFERENCES Orders(order_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_order_items_product
        FOREIGN KEY (product_id) REFERENCES Products(product_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 7. Payments Table
-- Stores payment method, settlement status, and net amount paid per order.
-- ----------------------------------------------------------------------------
CREATE TABLE Payments (
    payment_id      INT AUTO_INCREMENT,
    order_id        INT            NOT NULL,
    payment_method  VARCHAR(30)    NOT NULL,
    payment_status  VARCHAR(30)    NOT NULL DEFAULT 'Pending',
    amount_paid     DECIMAL(12, 2) NOT NULL,
    payment_date    DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    transaction_ref VARCHAR(60)    NULL,

    CONSTRAINT pk_payments PRIMARY KEY (payment_id),
    CONSTRAINT uq_payments_order UNIQUE (order_id),
    CONSTRAINT uq_payments_tx_ref UNIQUE (transaction_ref),
    CONSTRAINT chk_payments_amount CHECK (amount_paid >= 0),
    CONSTRAINT chk_payments_method CHECK (
        payment_method IN ('Credit Card', 'Debit Card', 'UPI', 'Net Banking', 'Wallet', 'COD')
    ),
    CONSTRAINT chk_payments_status CHECK (
        payment_status IN ('Pending', 'Completed', 'Failed', 'Refunded')
    ),
    CONSTRAINT fk_payments_order
        FOREIGN KEY (order_id) REFERENCES Orders(order_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 8. Deliveries Table
-- Tracks logistics partner, expected vs. actual delivery dates, and status.
-- ----------------------------------------------------------------------------
CREATE TABLE Deliveries (
    delivery_id            INT AUTO_INCREMENT,
    order_id               INT         NOT NULL,
    courier_partner        VARCHAR(80) NOT NULL,
    tracking_number        VARCHAR(50) NOT NULL,
    shipped_date           DATETIME    NULL,
    expected_delivery_date DATE        NOT NULL,
    actual_delivery_date   DATE        NULL,
    delivery_status        VARCHAR(30) NOT NULL DEFAULT 'Processing',

    CONSTRAINT pk_deliveries PRIMARY KEY (delivery_id),
    CONSTRAINT uq_deliveries_order UNIQUE (order_id),
    CONSTRAINT uq_deliveries_tracking UNIQUE (tracking_number),
    CONSTRAINT chk_deliveries_status CHECK (
        delivery_status IN ('Processing', 'Shipped', 'In Transit', 'Delivered', 'Delayed', 'Cancelled')
    ),
    CONSTRAINT fk_deliveries_order
        FOREIGN KEY (order_id) REFERENCES Orders(order_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 9. Reviews Table
-- Stores customer ratings and feedback for products.
-- ----------------------------------------------------------------------------
CREATE TABLE Reviews (
    review_id      INT AUTO_INCREMENT,
    product_id     INT          NOT NULL,
    customer_id    INT          NOT NULL,
    rating         TINYINT      NOT NULL,
    review_comment VARCHAR(500) NULL,
    review_date    DATE         NOT NULL,

    CONSTRAINT pk_reviews PRIMARY KEY (review_id),
    CONSTRAINT uq_reviews_product_customer UNIQUE (product_id, customer_id),
    CONSTRAINT chk_reviews_rating CHECK (rating BETWEEN 1 AND 5),
    CONSTRAINT fk_reviews_product
        FOREIGN KEY (product_id) REFERENCES Products(product_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_reviews_customer
        FOREIGN KEY (customer_id) REFERENCES Customers(customer_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE
) ENGINE=InnoDB;
