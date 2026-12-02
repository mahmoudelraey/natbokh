-- App settings live in the database and are edited from the admin (الإعدادات).
-- On the first start they are copied once from application.yml / environment
-- variables; after that the database wins. Secrets (API keys) are stored
-- encrypted with SETTINGS_SECRET; the admin password is stored as a hash.

CREATE TABLE app_setting (
    setting_key  VARCHAR(100) PRIMARY KEY,
    value        TEXT,
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- AI services the suggestions are asked from (all in parallel).
CREATE TABLE ai_provider (
    id               VARCHAR(40)  PRIMARY KEY,
    label            VARCHAR(80)  NOT NULL,
    type             VARCHAR(20)  NOT NULL DEFAULT 'openai',   -- openai | ollama
    enabled          BOOLEAN      NOT NULL DEFAULT TRUE,
    base_url         VARCHAR(500) NOT NULL,
    api_key          TEXT,                                     -- encrypted
    model            VARCHAR(200) NOT NULL,
    timeout_seconds  INT          NOT NULL DEFAULT 60,
    daily_limit      INT          NOT NULL DEFAULT 0,          -- 0 = no limit
    max_concurrent   INT          NOT NULL DEFAULT 4,
    max_tokens       INT,                                      -- null = the general value
    extra_body       TEXT,                                     -- JSON object sent as-is
    sort_order       INT          NOT NULL DEFAULT 0,
    updated_at       TIMESTAMPTZ  NOT NULL DEFAULT now()
);
