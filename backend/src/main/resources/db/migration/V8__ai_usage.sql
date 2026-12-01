-- How many AI requests each phone (and each network address) made per day.
-- Only requests that really call an AI service are counted; saved or cached
-- answers are free.
CREATE TABLE ai_usage (
    usage_key  VARCHAR(80) NOT NULL,   -- "d:<device id>" or "ip:<address>"
    day        DATE        NOT NULL,
    used       INT         NOT NULL DEFAULT 0,
    PRIMARY KEY (usage_key, day)
);
CREATE INDEX ai_usage_day_idx ON ai_usage (day);
