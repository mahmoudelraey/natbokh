-- AI dishes the automatic check found aren't Egyptian home dishes (saved as REJECTED,
-- so the admin can see them and bring one back).
alter table ai_dish add column not_egyptian boolean not null default false;

-- What people searched for in the app and didn't find (no device or user: just the words).
-- The admin sees the most searched ones, to know which recipes to add next.
create table search_miss (
    query_key   varchar(80)  primary key,           -- comparable form (DishNames.key)
    query       varchar(80)  not null,               -- as typed, the latest time
    times       integer      not null default 1,
    first_at    timestamptz  not null default now(),
    last_at     timestamptz  not null default now()
);
create index search_miss_times on search_miss (times desc);
