-- =============================================================================
-- Third Normal Form (3NF) model — retail sales domain (Inmon-style core)
-- =============================================================================
-- 3NF eliminates redundancy: every non-key attribute depends on THE key, the
-- WHOLE key, and NOTHING BUT the key. Each fact is stored exactly once, and
-- referential integrity is enforced with foreign keys. This is the natural
-- shape for an operational system of record or a normalized enterprise core.
--
-- Contrast with the star schema: here geography is NOT repeated on every
-- customer row — it lives once in its own table and is referenced. Great for
-- write integrity, more joins for analytics.
-- =============================================================================

-- Geography is factored out so a city/region/country is stored once.
CREATE TABLE geography (
    geography_id    BIGINT      PRIMARY KEY,
    city            VARCHAR(100) NOT NULL,
    region          VARCHAR(100) NOT NULL,
    country         VARCHAR(100) NOT NULL,
    UNIQUE (city, region, country)
);

CREATE TABLE customer_segment (
    segment_id      INTEGER     PRIMARY KEY,
    segment_name    VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE customer (
    customer_id     BIGINT      PRIMARY KEY,
    customer_code   VARCHAR(32) NOT NULL UNIQUE,    -- natural/business key
    customer_name   VARCHAR(200) NOT NULL,
    email           VARCHAR(255),
    geography_id    BIGINT      REFERENCES geography(geography_id),
    segment_id      INTEGER     REFERENCES customer_segment(segment_id)
);

CREATE TABLE product_category (
    category_id     INTEGER     PRIMARY KEY,
    category_name   VARCHAR(100) NOT NULL,
    subcategory_name VARCHAR(100) NOT NULL,
    UNIQUE (category_name, subcategory_name)
);

CREATE TABLE product (
    product_id      BIGINT      PRIMARY KEY,
    sku             VARCHAR(32) NOT NULL UNIQUE,    -- natural key
    product_name    VARCHAR(200) NOT NULL,
    category_id     INTEGER     REFERENCES product_category(category_id),
    brand           VARCHAR(100),
    unit_cost       NUMERIC(12,2),
    list_price      NUMERIC(12,2)
);

CREATE TABLE store (
    store_id        BIGINT      PRIMARY KEY,
    store_code      VARCHAR(32) NOT NULL UNIQUE,
    store_name      VARCHAR(200) NOT NULL,
    store_type      VARCHAR(50),
    geography_id    BIGINT      REFERENCES geography(geography_id)
);

-- An order header — one row per order.
CREATE TABLE sales_order (
    order_id        BIGINT      PRIMARY KEY,
    order_number    VARCHAR(32) NOT NULL UNIQUE,
    customer_id     BIGINT      NOT NULL REFERENCES customer(customer_id),
    store_id        BIGINT      NOT NULL REFERENCES store(store_id),
    order_date      DATE        NOT NULL
);

-- Order lines — one row per product per order. Measures stored once.
CREATE TABLE order_line (
    order_id        BIGINT      NOT NULL REFERENCES sales_order(order_id),
    line_number     INTEGER     NOT NULL,
    product_id      BIGINT      NOT NULL REFERENCES product(product_id),
    quantity        INTEGER     NOT NULL CHECK (quantity > 0),
    unit_price      NUMERIC(12,2) NOT NULL,
    discount_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    PRIMARY KEY (order_id, line_number)
);

CREATE INDEX ix_order_line_product ON order_line (product_id);
CREATE INDEX ix_sales_order_customer ON sales_order (customer_id);
CREATE INDEX ix_sales_order_date ON sales_order (order_date);

-- -----------------------------------------------------------------------------
-- The SAME analytical question as the star schema — note the extra joins
-- required because the model is normalized:
--   "Monthly profit by product category and region for 2026."
-- -----------------------------------------------------------------------------
-- SELECT EXTRACT(YEAR  FROM o.order_date)  AS yr,
--        EXTRACT(MONTH FROM o.order_date)  AS mo,
--        pc.category_name,
--        g.region,
--        SUM(ol.quantity * ol.unit_price - ol.discount_amount)        AS sales,
--        SUM(ol.quantity * ol.unit_price - ol.discount_amount
--            - ol.quantity * p.unit_cost)                             AS profit
-- FROM   order_line       ol
-- JOIN   sales_order      o  ON o.order_id    = ol.order_id
-- JOIN   product          p  ON p.product_id  = ol.product_id
-- JOIN   product_category pc ON pc.category_id = p.category_id
-- JOIN   store            s  ON s.store_id    = o.store_id
-- JOIN   geography        g  ON g.geography_id = s.geography_id
-- WHERE  o.order_date >= DATE '2026-01-01'
--   AND  o.order_date <  DATE '2027-01-01'
-- GROUP BY yr, mo, pc.category_name, g.region
-- ORDER BY yr, mo, pc.category_name, g.region;
