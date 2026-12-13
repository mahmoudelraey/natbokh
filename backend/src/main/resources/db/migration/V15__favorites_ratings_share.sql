-- "المفضلة" on the account (it was only on the phone), star ratings + comments after
-- cooking, and the settings for shared dish links (/d/{id}).

CREATE TABLE favorite_dish (
    user_id    BIGINT       NOT NULL REFERENCES app_user (id) ON DELETE CASCADE,
    dish_id    VARCHAR(80)  NOT NULL,
    dish_name  VARCHAR(120) NOT NULL,
    dish_json  TEXT         NOT NULL,   -- a copy, so AI dishes still open later
    added_at   TIMESTAMPTZ  NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, dish_id)
);

-- One rating per phone per dish (rating again replaces it). Deleting the account deletes its ratings.
CREATE TABLE dish_rating (
    id          BIGSERIAL    PRIMARY KEY,
    dish_id     VARCHAR(80)  NOT NULL,
    dish_name   VARCHAR(120) NOT NULL,
    device_id   VARCHAR(64)  NOT NULL,
    user_id     BIGINT       REFERENCES app_user (id) ON DELETE CASCADE,
    stars       SMALLINT     NOT NULL CHECK (stars BETWEEN 1 AND 5),
    comment     VARCHAR(300),
    ip          VARCHAR(64),
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    UNIQUE (device_id, dish_id)
);
CREATE INDEX dish_rating_dish_idx ON dish_rating (dish_id, created_at DESC);
CREATE INDEX dish_rating_recent_idx ON dish_rating (created_at DESC);
CREATE INDEX dish_rating_ip_idx ON dish_rating (ip, created_at);

-- SHA-256 of the app's signing key(s), so shared links open the app directly (Android App Links).
-- Play Console → App integrity → App signing. Edited in the admin: الإعدادات → مشاركة الأكلات.
INSERT INTO app_setting (setting_key, value) VALUES ('share.android-cert-sha256', '')
ON CONFLICT (setting_key) DO NOTHING;
