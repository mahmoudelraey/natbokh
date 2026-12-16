-- Chocolate and banana, to pick when choosing sweets. No recipe of ours uses them yet, so
-- picking only these asks the AI.
insert into ingredient (name, emoji, staple, selectable, sort_order, category) values
    ('موز', '🍌', false, true, 244, 'VEGETABLES'),
    ('شوكولاتة', '🍫', false, true, 740, 'SPICES')
on conflict (name) do nothing;

insert into ingredient_alias (ingredient_id, alias)
select i.id, v.alias
from (values
    ('شوكولاتة', 'شوكولاته'),
    ('شوكولاتة', 'شيكولاتة'),
    ('شوكولاتة', 'شوكلاتة')
) as v (name, alias)
join ingredient i on i.name = v.name
on conflict do nothing;

-- A clearer picture than the salt shaker.
update ingredient set emoji = '🌼' where name = 'فانيليا' and emoji = '🧂';
update ingredient set emoji = '🟤' where name = 'كاكاو' and emoji = '🍫';
