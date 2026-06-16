-- ============================================================
--  FoodGuard — PostgreSQL Schema
-- ============================================================

-- Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ── Users ──────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS users (
    id         UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
    username   VARCHAR(64) UNIQUE NOT NULL,
    email      VARCHAR(255) UNIQUE,
    password   TEXT        NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ── Categories ─────────────────────────────────────────────
-- (seeded; users can't create/delete, just use)
CREATE TABLE IF NOT EXISTS categories (
    id    SERIAL      PRIMARY KEY,
    slug  VARCHAR(64) UNIQUE NOT NULL,
    name  VARCHAR(128) NOT NULL,
    icon  VARCHAR(8)   DEFAULT '📦'
);

INSERT INTO categories (slug, name, icon) VALUES
    ('dairy',    'Молочные',        '🥛'),
    ('meat',     'Мясные',          '🥩'),
    ('veggies',  'Овощи',           '🥦'),
    ('fruits',   'Фрукты',          '🍊'),
    ('drinks',   'Напитки',         '🥤'),
    ('bakery',   'Хлебобулочные',   '🍞'),
    ('sauces',   'Соусы',           '🫙'),
    ('frozen',   'Замороженные',    '❄️'),
    ('other',    'Другое',          '📦')
ON CONFLICT (slug) DO NOTHING;

-- ── Products ───────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS products (
    id          UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id     UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name        VARCHAR(256) NOT NULL,
    category_id INTEGER     REFERENCES categories(id) ON DELETE SET NULL,
    expiry_date DATE        NOT NULL,
    added_at    TIMESTAMPTZ DEFAULT NOW(),
    updated_at  TIMESTAMPTZ DEFAULT NOW(),
    notes       TEXT        DEFAULT '',
    quantity    NUMERIC(10,2) DEFAULT 1,
    unit        VARCHAR(16) DEFAULT 'шт',
    barcode     VARCHAR(64) DEFAULT '',
    is_deleted  BOOLEAN     DEFAULT FALSE
);

CREATE INDEX IF NOT EXISTS idx_products_user_id    ON products(user_id);
CREATE INDEX IF NOT EXISTS idx_products_expiry     ON products(expiry_date);
CREATE INDEX IF NOT EXISTS idx_products_deleted    ON products(is_deleted);

-- Full-text search index
CREATE INDEX IF NOT EXISTS idx_products_fts
    ON products USING GIN(to_tsvector('russian', name || ' ' || COALESCE(notes, '')));

-- ── Shopping list ──────────────────────────────────────────
CREATE TABLE IF NOT EXISTS shopping_list (
    id          UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id     UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name        VARCHAR(256) NOT NULL,
    category_id INTEGER     REFERENCES categories(id) ON DELETE SET NULL,
    quantity    NUMERIC(10,2) DEFAULT 1,
    unit        VARCHAR(16) DEFAULT 'шт',
    is_done     BOOLEAN     DEFAULT FALSE,
    added_at    TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_shopping_user_id ON shopping_list(user_id);

-- ── Trigger: updated_at auto-update ────────────────────────
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_products_updated ON products;
CREATE TRIGGER trg_products_updated
    BEFORE UPDATE ON products
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_users_updated ON users;
CREATE TRIGGER trg_users_updated
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ── Seed demo user (password: 123456) ──────────────────────
INSERT INTO users (username, email, password)
VALUES (
    'demo',
    'demo@foodguard.app',
    crypt('123456', gen_salt('bf'))
) ON CONFLICT (username) DO NOTHING;
