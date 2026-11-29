-- Ingredients the user can pick, plus pantry staples (oil, salt, water...)
create table ingredient (
    id          bigserial    primary key,
    name        varchar(60)  not null unique,
    emoji       varchar(16),
    -- Assumed to be in every kitchen: never reported as missing.
    staple      boolean      not null default false,
    -- Shown as a chip on the home screen.
    selectable  boolean      not null default true,
    sort_order  int          not null default 0
);

-- Other words people say for the same ingredient (دجاج -> فراخ).
create table ingredient_alias (
    ingredient_id bigint      not null references ingredient (id) on delete cascade,
    alias         varchar(60) not null,
    primary key (ingredient_id, alias)
);

create table dish (
    id             varchar(60)  primary key,          -- slug, e.g. "kabsa"
    name           varchar(120) not null,
    subtitle       varchar(160),
    minutes        int          not null check (minutes > 0),
    level          varchar(40)  not null,
    base_servings  int          not null default 4 check (base_servings > 0),
    card_color     varchar(7)   not null,
    base_color     varchar(7)   not null,
    topping_color  varchar(7)   not null,
    card_image     varchar(255),
    hero_image     varchar(255),
    active         boolean      not null default true,
    created_at     timestamptz  not null default now()
);

create table dish_mood (
    dish_id varchar(60) not null references dish (id) on delete cascade,
    mood    varchar(20) not null check (mood in ('FAST', 'LIGHT', 'FAMILY', 'HEALTHY')),
    primary key (dish_id, mood)
);

create table dish_meal (
    dish_id varchar(60) not null references dish (id) on delete cascade,
    meal    varchar(20) not null check (meal in ('BREAKFAST', 'LUNCH', 'DINNER')),
    primary key (dish_id, meal)
);

create table dish_ingredient (
    id            bigserial    primary key,
    dish_id       varchar(60)  not null references dish (id) on delete cascade,
    ingredient_id bigint       not null references ingredient (id),
    qty           numeric(7,2) not null check (qty > 0),
    unit          varchar(30)  not null,
    sort_order    int          not null,
    unique (dish_id, ingredient_id)
);

create table cook_step (
    id           bigserial    primary key,
    dish_id      varchar(60)  not null references dish (id) on delete cascade,
    sort_order   int          not null,
    instruction  varchar(500) not null,
    seconds      int          not null default 0 check (seconds >= 0),
    unique (dish_id, sort_order)
);

-- Ingredients used in a step (chips in cook mode).
create table cook_step_ingredient (
    step_id       bigint not null references cook_step (id) on delete cascade,
    ingredient_id bigint not null references ingredient (id),
    primary key (step_id, ingredient_id)
);

create index idx_dish_ingredient_dish on dish_ingredient (dish_id);
create index idx_cook_step_dish on cook_step (dish_id);
create index idx_dish_meal_meal on dish_meal (meal);
