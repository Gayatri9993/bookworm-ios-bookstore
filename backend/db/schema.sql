-- Bookworm data model (PostgreSQL). Money is stored as integer cents.
-- 1 gift point is worth 1 cent.

CREATE TABLE IF NOT EXISTS users (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name          TEXT        NOT NULL CHECK (char_length(name) BETWEEN 1 AND 60),
    email         TEXT        NOT NULL UNIQUE,
    password_hash TEXT        NOT NULL,
    gift_points   INTEGER     NOT NULL DEFAULT 500 CHECK (gift_points >= 0),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS categories (
    id   SERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS brands (
    id   SERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS books (
    id            SERIAL PRIMARY KEY,
    title         TEXT          NOT NULL UNIQUE,
    author        TEXT          NOT NULL,
    description   TEXT          NOT NULL,
    price_cents   INTEGER       NOT NULL CHECK (price_cents > 0),
    rating        NUMERIC(2, 1) NOT NULL DEFAULT 0 CHECK (rating BETWEEN 0 AND 5),
    stock         INTEGER       NOT NULL DEFAULT 0 CHECK (stock >= 0),
    delivery_days INTEGER       NOT NULL DEFAULT 5 CHECK (delivery_days BETWEEN 1 AND 30),
    cover_symbol  TEXT          NOT NULL DEFAULT 'book.closed',
    cover_color   TEXT          NOT NULL DEFAULT 'blue',
    category_id   INTEGER       NOT NULL REFERENCES categories (id),
    brand_id      INTEGER       NOT NULL REFERENCES brands (id)
);
CREATE INDEX IF NOT EXISTS idx_books_category ON books (category_id);
CREATE INDEX IF NOT EXISTS idx_books_brand ON books (brand_id);

CREATE TABLE IF NOT EXISTS addresses (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    label       TEXT NOT NULL,
    line1       TEXT NOT NULL,
    city        TEXT NOT NULL,
    state       TEXT NOT NULL,
    postal_code TEXT NOT NULL,
    country     TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_addresses_user ON addresses (user_id);

CREATE TABLE IF NOT EXISTS orders (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id          UUID        NOT NULL REFERENCES users (id),
    status           TEXT        NOT NULL DEFAULT 'PLACED' CHECK (status IN ('PLACED', 'CANCELLED')),
    payment_method   TEXT        NOT NULL CHECK (payment_method IN ('CARD', 'UPI', 'NET_BANKING', 'COD')),
    subtotal_cents   INTEGER     NOT NULL CHECK (subtotal_cents >= 0),
    points_redeemed  INTEGER     NOT NULL DEFAULT 0 CHECK (points_redeemed >= 0),
    total_cents      INTEGER     NOT NULL CHECK (total_cents >= 0),
    shipping_address JSONB       NOT NULL,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    cancelled_at     TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_orders_user ON orders (user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS order_items (
    id               SERIAL PRIMARY KEY,
    order_id         UUID    NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
    book_id          INTEGER NOT NULL REFERENCES books (id),
    quantity         INTEGER NOT NULL CHECK (quantity BETWEEN 1 AND 10),
    unit_price_cents INTEGER NOT NULL CHECK (unit_price_cents > 0),
    UNIQUE (order_id, book_id)
);
