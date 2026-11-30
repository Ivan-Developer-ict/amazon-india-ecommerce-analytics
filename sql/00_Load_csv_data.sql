DROP TABLE IF EXISTS raw_amazon_ecommerce;

CREATE TABLE raw_amazon_ecommerce (
    user_id             TEXT,
    product_id          TEXT,
    category            TEXT,
    subcategory         TEXT,
    brand               TEXT,
    price               NUMERIC(12, 2),
    discount            NUMERIC(6, 2),
    final_price         NUMERIC(12, 2),
    rating              NUMERIC(3, 1),
    review_count        INTEGER,
    stock               INTEGER,
    seller_id           TEXT,
    seller_rating       NUMERIC(3, 1),
    purchase_date       DATE,
    shipping_time_days  INTEGER,
    location            TEXT,
    device              TEXT,
    payment_method      TEXT,
    is_returned         BOOLEAN,
    delivery_status     TEXT
);

-- Carga local desde psql / DataGrip / VS Code pgsql:
-- \copy public.raw_amazon_ecommerce FROM 'data/raw/amazon_ecommerce_1M.csv' WITH (FORMAT csv, HEADER true, DELIMITER ',', ENCODING 'UTF8');