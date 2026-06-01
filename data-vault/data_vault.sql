-- =============================================================================
-- Data Vault 2.0 model — retail sales domain
-- =============================================================================
-- Data Vault 2.0 separates three concerns into three table types:
--
--   HUB       = a unique list of business keys (the things the business cares
--               about: a customer, a product, an order). Immutable, insert-only.
--   LINK      = a relationship / transaction between business keys (an order
--               line connects an order, a product, a store, a date).
--   SATELLITE = the descriptive, changing context for a hub or link, fully
--               historized (every version is kept, never updated in place).
--
-- Key 2.0 conventions used below:
--   * Hash keys (HK) as primary keys — deterministic hash of the business key,
--     so loads are parallelizable and source-system-independent.
--   * load_date + record_source on every row — full lineage and auditability.
--   * Satellites carry a hashdiff to detect changes cheaply.
-- =============================================================================

-- =========================== HUBS ============================================

CREATE TABLE hub_customer (
    customer_hk     CHAR(32)    PRIMARY KEY,        -- MD5/SHA hash of customer_id
    customer_id     VARCHAR(32) NOT NULL UNIQUE,    -- business key
    load_date       TIMESTAMP   NOT NULL,
    record_source   VARCHAR(100) NOT NULL
);

CREATE TABLE hub_product (
    product_hk      CHAR(32)    PRIMARY KEY,
    product_id      VARCHAR(32) NOT NULL UNIQUE,
    load_date       TIMESTAMP   NOT NULL,
    record_source   VARCHAR(100) NOT NULL
);

CREATE TABLE hub_order (
    order_hk        CHAR(32)    PRIMARY KEY,
    order_number    VARCHAR(32) NOT NULL UNIQUE,
    load_date       TIMESTAMP   NOT NULL,
    record_source   VARCHAR(100) NOT NULL
);

CREATE TABLE hub_store (
    store_hk        CHAR(32)    PRIMARY KEY,
    store_id        VARCHAR(32) NOT NULL UNIQUE,
    load_date       TIMESTAMP   NOT NULL,
    record_source   VARCHAR(100) NOT NULL
);

-- =========================== LINKS ===========================================

-- An order-line is the transaction connecting order + product + store + date.
-- The link's own hash key is derived from the combination of its parent keys.
CREATE TABLE link_order_line (
    order_line_hk   CHAR(32)    PRIMARY KEY,        -- hash of (order_hk, product_hk, store_hk)
    order_hk        CHAR(32)    NOT NULL REFERENCES hub_order(order_hk),
    product_hk      CHAR(32)    NOT NULL REFERENCES hub_product(product_hk),
    store_hk        CHAR(32)    NOT NULL REFERENCES hub_store(store_hk),
    order_date      DATE        NOT NULL,           -- low-cardinality, kept on the link
    load_date       TIMESTAMP   NOT NULL,
    record_source   VARCHAR(100) NOT NULL
);

-- Customer placed an order — a separate relationship, separately tracked.
CREATE TABLE link_customer_order (
    customer_order_hk CHAR(32)  PRIMARY KEY,        -- hash of (customer_hk, order_hk)
    customer_hk     CHAR(32)    NOT NULL REFERENCES hub_customer(customer_hk),
    order_hk        CHAR(32)    NOT NULL REFERENCES hub_order(order_hk),
    load_date       TIMESTAMP   NOT NULL,
    record_source   VARCHAR(100) NOT NULL
);

-- =========================== SATELLITES ======================================

-- Descriptive context for a customer. New row on every change; nothing updated.
CREATE TABLE sat_customer_details (
    customer_hk     CHAR(32)    NOT NULL REFERENCES hub_customer(customer_hk),
    load_date       TIMESTAMP   NOT NULL,
    load_end_date   TIMESTAMP,                      -- NULL = current version
    hashdiff        CHAR(32)    NOT NULL,           -- hash of the descriptive cols
    customer_name   VARCHAR(200),
    email           VARCHAR(255),
    city            VARCHAR(100),
    region          VARCHAR(100),
    country         VARCHAR(100),
    customer_segment VARCHAR(50),
    record_source   VARCHAR(100) NOT NULL,
    PRIMARY KEY (customer_hk, load_date)
);

-- Descriptive context for a product.
CREATE TABLE sat_product_details (
    product_hk      CHAR(32)    NOT NULL REFERENCES hub_product(product_hk),
    load_date       TIMESTAMP   NOT NULL,
    load_end_date   TIMESTAMP,
    hashdiff        CHAR(32)    NOT NULL,
    product_name    VARCHAR(200),
    category        VARCHAR(100),
    subcategory     VARCHAR(100),
    brand           VARCHAR(100),
    unit_cost       NUMERIC(12,2),
    list_price      NUMERIC(12,2),
    record_source   VARCHAR(100) NOT NULL,
    PRIMARY KEY (product_hk, load_date)
);

-- Measures for the order line live in a satellite on the link.
CREATE TABLE sat_order_line_measures (
    order_line_hk   CHAR(32)    NOT NULL REFERENCES link_order_line(order_line_hk),
    load_date       TIMESTAMP   NOT NULL,
    load_end_date   TIMESTAMP,
    hashdiff        CHAR(32)    NOT NULL,
    quantity        INTEGER,
    unit_price      NUMERIC(12,2),
    discount_amount NUMERIC(12,2),
    record_source   VARCHAR(100) NOT NULL,
    PRIMARY KEY (order_line_hk, load_date)
);

-- -----------------------------------------------------------------------------
-- Why this is more work but more durable:
--   * New source systems attach as new satellites without touching existing
--     tables — the model absorbs change instead of being refactored.
--   * Full history is intrinsic; you can reconstruct any past state.
--   * Loads are insert-only and parallel-friendly (hash keys, no lookups).
-- A downstream dimensional/star "information mart" is then built ON TOP of the
-- vault for consumption — Data Vault is a raw integration layer, not the
-- presentation layer.
-- -----------------------------------------------------------------------------
