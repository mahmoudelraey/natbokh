-- Users log in with their mobile number (no SMS check for now) and the app
-- keeps the dishes they finished cooking, shown by day (this week + last week).

CREATE TABLE app_user (
    id          BIGSERIAL PRIMARY KEY,
    phone       VARCHAR(16)  NOT NULL UNIQUE,   -- E.164, e.g. +201001234567
    name        VARCHAR(60),
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    last_login  TIMESTAMPTZ  NOT NULL DEFAULT now()
);

-- Only a SHA-256 of the token is stored, so a database leak can't be used to log in.
CREATE TABLE user_session (
    token_hash  CHAR(64)     PRIMARY KEY,
    user_id     BIGINT       NOT NULL REFERENCES app_user (id) ON DELETE CASCADE,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    last_seen   TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX user_session_user_idx ON user_session (user_id);

-- A copy of the dish is kept, so the recipe still opens even if an AI dish
-- is deleted later or a catalog dish changes.
CREATE TABLE cooked_dish (
    id          BIGSERIAL PRIMARY KEY,
    user_id     BIGINT       NOT NULL REFERENCES app_user (id) ON DELETE CASCADE,
    dish_id     VARCHAR(80)  NOT NULL,
    dish_name   VARCHAR(120) NOT NULL,
    dish_json   TEXT         NOT NULL,
    cooked_at   TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX cooked_dish_user_time_idx ON cooked_dish (user_id, cooked_at DESC);
