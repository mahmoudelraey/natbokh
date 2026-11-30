-- Which kitchen an AI dish belongs to (app.ai.cuisine). Only dishes of the current
-- cuisine are reused, so adding other countries later won't mix them up.
alter table ai_dish add column cuisine varchar(20) not null default 'EGYPTIAN';
create index ai_dish_cuisine_idx on ai_dish (cuisine, status);
