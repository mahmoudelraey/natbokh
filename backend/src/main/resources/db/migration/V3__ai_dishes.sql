-- Dishes written by the AI providers. Saved as they arrive so we can reuse them
-- (saves free quota) and promote the good ones to the catalog.
--
-- status:
--   PENDING   saved, not reviewed yet (reused in "اقتراحات ذكية", marked as AI)
--   TRUSTED   enough users cooked it to the end and liked it, or the admin approved it:
--             shown in the normal catalog like any other dish
--   REJECTED  disliked by users or rejected by the admin: never reused
--   HIDDEN    hidden by the admin
create table ai_dish (
    id              varchar(64)  primary key,          -- same id the app got, e.g. "ai-k3jdgroq-1"
    name            varchar(160) not null,
    name_key        varchar(160) not null unique,      -- normalized name, to merge duplicates
    provider        varchar(40)  not null,             -- who wrote it first: groq, gemini, ollama…
    status          varchar(16)  not null default 'PENDING'
                    check (status in ('PENDING', 'TRUSTED', 'REJECTED', 'HIDDEN')),
    -- true when the admin chose the status: automatic rules don't change it any more
    admin_locked    boolean      not null default false,
    meals           varchar(60)  not null default '',  -- "BREAKFAST,LUNCH" for quick filtering
    payload         jsonb        not null,             -- the full dish (DishDto JSON)
    times_suggested int          not null default 1,
    completions     int          not null default 0,   -- devices that really cooked it to the end
    likes           int          not null default 0,
    dislikes        int          not null default 0,
    created_at      timestamptz  not null default now(),
    updated_at      timestamptz  not null default now()
);

create index ai_dish_status_idx on ai_dish (status);

-- One row per device per dish ("الأكلة نجحت معاك؟"). Devices are anonymous ids
-- created by the app on first run.
create table ai_dish_feedback (
    dish_id     varchar(64) not null references ai_dish (id) on delete cascade,
    device_id   varchar(64) not null,
    completed   boolean     not null default false,  -- reached the last step
    seconds     int         not null default 0,      -- time spent in the cook screen
    valid       boolean     not null default false,  -- completed AND spent a realistic time
    liked       boolean,                             -- null = didn't answer
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now(),
    primary key (dish_id, device_id)
);
