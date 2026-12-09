-- Cooks from people who aren't logged in, so they count on "الأكتر طبخاً النهارده".
-- One row per phone (anonymous app id) per dish per day: the key makes repeats free.
-- Not shown anywhere else (there is no account to show them in).
CREATE TABLE anonymous_cook (
    device_id   VARCHAR(64)  NOT NULL,
    dish_id     VARCHAR(80)  NOT NULL,
    cook_day    DATE         NOT NULL,          -- Egypt day
    dish_name   VARCHAR(120) NOT NULL,
    dish_json   TEXT         NOT NULL,
    ip          VARCHAR(64),                    -- only to cap spam per network
    cooked_at   TIMESTAMPTZ  NOT NULL DEFAULT now(),
    PRIMARY KEY (device_id, dish_id, cook_day)
);
CREATE INDEX anonymous_cook_time_idx ON anonymous_cook (cooked_at);
CREATE INDEX anonymous_cook_ip_day_idx ON anonymous_cook (ip, cook_day);
