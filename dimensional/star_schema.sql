-- =============================================================================
-- Kimball dimensional model — retail sales star schema
-- =============================================================================
-- One central FACT table (fact_sales) at the grain of "one row per order line",
-- surrounded by conformed DIMENSION tables. Dimensions are deliberately
-- denormalized so that BI queries need few joins and run fast.
--
-- Grain statement (the single most important design decision):
--   fact_sales = one row per product per order (i.e. per order line item).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Date dimension. A "role-playing" dimension reused for order date, ship date,
-- etc. Pre-populated for the full calendar so reports never miss a day.
-- -----------------------------------------------------------------------------
CREATE TABLE dim_date (
    date_key            INTEGER     PRIMARY KEY,   -- surrogate, e.g. 20260115
    full_date           DATE        NOT NULL,
    day_of_week         SMALLINT    NOT NULL,      -- 1 = Monday
    day_name            VARCHAR(9)  NOT NULL,
    day_of_month        SMALLINT    NOT NULL,
    week_of_year        SMALLINT    NOT NULL,
    month_number        SMALLINT    NOT NULL,
    month_name          VARCHAR(9)  NOT NULL,
    quarter             SMALLINT    NOT NULL,
    year                SMALLINT    NOT NULL,
    is_weekend          BOOLEAN     NOT NULL,
    is_holiday          BOOLEAN     NOT NULL DEFAULT FALSE
);

-- -----------------------------------------------------------------------------
-- Customer dimension. Denormalized: geography attributes live right here rather
-- than in a snowflaked sub-table, so a query can group by city/region directly.
-- -----------------------------------------------------------------------------
CREATE TABLE dim_customer (
    customer_key        BIGINT      PRIMARY KEY,   -- surrogate key
    customer_id         VARCHAR(32) NOT NULL,      -- natural/business key
    customer_name       VARCHAR(200) NOT NULL,
    email               VARCHAR(255),
    city                VARCHAR(100),
    region              VARCHAR(100),
    country             VARCHAR(100),
    customer_segment    VARCHAR(50),               -- e.g. Consumer / SMB / Enterprise
    effective_date      DATE        NOT NULL,
    expiry_date         DATE        NOT NULL DEFAULT DATE '9999-12-31',
    is_current          BOOLEAN     NOT NULL DEFAULT TRUE
);

-- -----------------------------------------------------------------------------
-- Product dimension.
-- -----------------------------------------------------------------------------
CREATE TABLE dim_product (
    product_key         BIGINT      PRIMARY KEY,   -- surrogate key
    product_id          VARCHAR(32) NOT NULL,      -- natural key (SKU)
    product_name        VARCHAR(200) NOT NULL,
    category            VARCHAR(100),
    subcategory         VARCHAR(100),
    brand               VARCHAR(100),
    unit_cost           NUMERIC(12,2),
    list_price          NUMERIC(12,2)
);

-- -----------------------------------------------------------------------------
-- Store dimension.
-- -----------------------------------------------------------------------------
CREATE TABLE dim_store (
    store_key           BIGINT      PRIMARY KEY,
    store_id            VARCHAR(32) NOT NULL,
    store_name          VARCHAR(200) NOT NULL,
    store_type          VARCHAR(50),               -- e.g. Flagship / Outlet / Online
    city                VARCHAR(100),
    region              VARCHAR(100),
    country             VARCHAR(100)
);

-- -----------------------------------------------------------------------------
-- FACT table. Foreign keys to every dimension + additive numeric measures.
-- Measures are chosen to be additive across all dimensions where possible.
-- -----------------------------------------------------------------------------
CREATE TABLE fact_sales (
    sales_key           BIGINT      PRIMARY KEY,   -- surrogate
    -- Dimension foreign keys -------------------------------------------------
    order_date_key      INTEGER     NOT NULL REFERENCES dim_date(date_key),
    customer_key        BIGINT      NOT NULL REFERENCES dim_customer(customer_key),
    product_key         BIGINT      NOT NULL REFERENCES dim_product(product_key),
    store_key           BIGINT      NOT NULL REFERENCES dim_store(store_key),
    -- Degenerate dimension: the order number lives on the fact, not a dim -----
    order_number        VARCHAR(32) NOT NULL,
    -- Additive measures ------------------------------------------------------
    quantity            INTEGER     NOT NULL,
    unit_price          NUMERIC(12,2) NOT NULL,
    discount_amount     NUMERIC(12,2) NOT NULL DEFAULT 0,
    extended_sales      NUMERIC(14,2) NOT NULL,    -- quantity * unit_price - discount
    cost_amount         NUMERIC(14,2) NOT NULL,    -- quantity * unit_cost
    profit_amount       NUMERIC(14,2) NOT NULL     -- extended_sales - cost_amount
);

-- Indexes that matter for a star schema: one per dimension FK so the optimizer
-- can do a "star join" (filter dims, then probe the fact).
CREATE INDEX ix_fact_sales_order_date ON fact_sales (order_date_key);
CREATE INDEX ix_fact_sales_customer   ON fact_sales (customer_key);
CREATE INDEX ix_fact_sales_product    ON fact_sales (product_key);
CREATE INDEX ix_fact_sales_store      ON fact_sales (store_key);

-- -----------------------------------------------------------------------------
-- Example analytical query the star schema makes trivial:
--   "Monthly profit by product category and region for 2026."
-- Note how few joins this needs versus the 3NF equivalent.
-- -----------------------------------------------------------------------------
-- SELECT d.year, d.month_name, p.category, s.region,
--        SUM(f.extended_sales) AS sales,
--        SUM(f.profit_amount)  AS profit
-- FROM   fact_sales f
-- JOIN   dim_date    d ON d.date_key    = f.order_date_key
-- JOIN   dim_product p ON p.product_key = f.product_key
-- JOIN   dim_store   s ON s.store_key   = f.store_key
-- WHERE  d.year = 2026
-- GROUP BY d.year, d.month_number, d.month_name, p.category, s.region
-- ORDER BY d.month_number, p.category, s.region;
