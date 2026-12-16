-- Homemade baladi bread, mixed pickles and jam: the last library photos without a recipe.
-- They have no mood on purpose: they go next to a meal, so they never come first for a mood.
-- Safe on a database where the admin already added dishes: a dish whose id or name already
-- exists is skipped, together with its ingredients and steps.

-- ---------------------------------------------------------------
-- Ingredients these recipes need that we didn't have
-- ---------------------------------------------------------------
insert into ingredient (name, emoji, staple, selectable, sort_order, category) values
    ('لفت', '🥕', false, true, 237, 'VEGETABLES'),
    ('فراولة', '🍓', false, true, 238, 'VEGETABLES'),
    ('خميرة', '🍞', false, true, 524, 'STARCHES')
on conflict (name) do nothing;

insert into ingredient_alias (ingredient_id, alias)
select i.id, v.alias
from (values
    ('لفت', 'لفت بلدي'),
    ('فراولة', 'فراوله'),
    ('خميرة', 'خميرة فورية'),
    ('خميرة', 'خميره')
) as v (name, alias)
join ingredient i on i.name = v.name
on conflict do nothing;

-- ---------------------------------------------------------------
-- Which dishes are new on this database
-- ---------------------------------------------------------------
create temporary table v20_new_dish (id varchar(60) primary key);

insert into v20_new_dish (id)
select v.id
from (values
    ('baladi-bread', 'عيش بلدي'),
    ('mixed-pickles', 'مخلل مشكل'),
    ('jam-cream-honey', 'مربى وقشطة وعسل')
) as v (id, name)
where not exists (select 1 from dish d where d.id = v.id or d.name = v.name);

-- ---------------------------------------------------------------
-- Dishes
-- ---------------------------------------------------------------
insert into dish (id, name, subtitle, minutes, level, base_servings,
                  card_color, base_color, topping_color, card_image, hero_image)
select v.*
from (values
    ('baladi-bread', 'عيش بلدي', 'عيش البيت السخن', 110, 'متوسطة', 8, '#FF7A59', '#8B5A2B', '#E8C07A', '/api/v1/images/library/baladi-bread.jpg', '/api/v1/images/library/baladi-bread.jpg'),
    ('mixed-pickles', 'مخلل مشكل', 'طرشي بيتي، بيجهز بعد ٥ أيام', 30, 'سهلة', 10, '#C8FF4D', '#D9442B', '#F2C46D', '/api/v1/images/library/mixed-pickles.jpg', '/api/v1/images/library/mixed-pickles.jpg'),
    ('jam-cream-honey', 'مربى وقشطة وعسل', 'مربى فراولة بيتي مع القشطة', 75, 'سهلة', 6, '#B9A6FF', '#D9442B', '#F2C46D', '/api/v1/images/library/jam-cream-honey.jpg', '/api/v1/images/library/jam-cream-honey.jpg')
) as v (id, name, subtitle, minutes, level, base_servings, card_color, base_color, topping_color, card_image, hero_image)
where v.id in (select id from v20_new_dish);

insert into dish_meal (dish_id, meal)
select v.dish_id, v.meal
from (values
    ('baladi-bread', 'BREAKFAST'),
    ('baladi-bread', 'DINNER'),
    ('mixed-pickles', 'BREAKFAST'),
    ('jam-cream-honey', 'BREAKFAST')
) as v (dish_id, meal)
where v.dish_id in (select id from v20_new_dish);

-- ---------------------------------------------------------------
-- Recipe ingredients
-- ---------------------------------------------------------------
insert into dish_ingredient (dish_id, ingredient_id, qty, unit, sort_order)
select v.dish_id, i.id, v.qty, v.unit, v.pos
from (values
    ('baladi-bread', 'دقيق', 4, 'كوب', 1),
    ('baladi-bread', 'خميرة', 1, 'ملعقة', 2),
    ('mixed-pickles', 'لفت', 2, 'حبة', 1),
    ('mixed-pickles', 'جزر', 3, 'حبة', 2),
    ('mixed-pickles', 'خيار', 4, 'حبة', 3),
    ('mixed-pickles', 'قرنبيط', 0.5, 'حبة', 4),
    ('mixed-pickles', 'فلفل حار', 4, 'حبة', 5),
    ('mixed-pickles', 'ثوم', 6, 'فص', 6),
    ('mixed-pickles', 'خل', 0.5, 'كوب', 7),
    ('jam-cream-honey', 'فراولة', 500, 'جرام', 1),
    ('jam-cream-honey', 'سكر', 1.5, 'كوب', 2),
    ('jam-cream-honey', 'ليمون', 1, 'حبة', 3),
    ('jam-cream-honey', 'قشطة', 1, 'علبة', 4),
    ('jam-cream-honey', 'عسل', 2, 'ملعقة', 5)
) as v (dish_id, name, qty, unit, pos)
join ingredient i on i.name = v.name
where v.dish_id in (select id from v20_new_dish);

-- ---------------------------------------------------------------
-- Cook steps (seconds = the step's timer, 0 = none)
-- ---------------------------------------------------------------
insert into cook_step (dish_id, sort_order, instruction, seconds)
select v.dish_id, v.pos, v.instruction, v.seconds
from (values
    ('baladi-bread', 1, 'اخلط الدقيق (نصه دقيق قمح كامل لو عندك) مع الخميرة ومعلقة ملح صغيرة ورشة سكر.', 0),
    ('baladi-bread', 2, 'ضيف كوب ونص مية دافية بالتدريج، واعجن لحد ما العجينة تبقى طرية وناعمة.', 600),
    ('baladi-bread', 3, 'غطّيها وسيبها تخمر لحد ما حجمها يتضاعف.', 3600),
    ('baladi-bread', 4, 'قسّمها ٨ كور، وافردها على ردة أو دقيق، وسيبها ترتاح.', 900),
    ('baladi-bread', 5, 'سخّن الفرن على أعلى درجة والصينية جواه، واخبز العيش على دفعات لحد ما ينفخ ويحمّر.', 300),
    ('mixed-pickles', 1, 'اغسل برطمان إزاز كبير بمية مغلية وسيبه ينشف.', 0),
    ('mixed-pickles', 2, 'اغلي لتر مية مع ٣ معالق كبيرة ملح، وسيبه يبرد خالص.', 300),
    ('mixed-pickles', 3, 'اغسل اللفت والجزر والخيار وقطّعهم، وقطّع القرنبيط زهرات.', 0),
    ('mixed-pickles', 4, 'رصّ الخضار في البرطمان مع الفلفل حار والثوم، وممكن تحط حتة بنجر عشان اللون.', 0),
    ('mixed-pickles', 5, 'صبّ المية بالملح والخل لحد ما يغطّوا الخضار كله، واقفل البرطمان كويس.', 0),
    ('mixed-pickles', 6, 'سيبه ٥ أيام في مكان ضل، وبعد كده احفظه في التلاجة. لو ظهر عليه عفن ارميه.', 0),
    ('jam-cream-honey', 1, 'اغسل الفراولة وشيل الورق وقطّعها، وسيبها مع السكر لحد ما تنزّل ميّتها.', 1800),
    ('jam-cream-honey', 2, 'حطّها على نار هادية وقلّب كل شوية لحد ما تتقل، وشيل الريم من على الوش.', 1500),
    ('jam-cream-honey', 3, 'ضيف عصير الليمون وسيبها تغلي شوية كمان.', 300),
    ('jam-cream-honey', 4, 'سيبها تبرد، واحفظها في برطمان نضيف في التلاجة.', 0),
    ('jam-cream-honey', 5, 'قدّمها مع القشطة ورش عليها العسل، ومعاها عيش سخن.', 0)
) as v (dish_id, pos, instruction, seconds)
where v.dish_id in (select id from v20_new_dish);

insert into cook_step_ingredient (step_id, ingredient_id)
select s.id, i.id
from (values
    ('baladi-bread', 1, 'دقيق'),
    ('baladi-bread', 1, 'خميرة'),
    ('baladi-bread', 2, 'مية'),
    ('mixed-pickles', 2, 'مية'),
    ('mixed-pickles', 2, 'ملح'),
    ('mixed-pickles', 3, 'لفت'),
    ('mixed-pickles', 3, 'جزر'),
    ('mixed-pickles', 3, 'خيار'),
    ('mixed-pickles', 3, 'قرنبيط'),
    ('mixed-pickles', 4, 'فلفل حار'),
    ('mixed-pickles', 4, 'ثوم'),
    ('mixed-pickles', 5, 'خل'),
    ('jam-cream-honey', 1, 'فراولة'),
    ('jam-cream-honey', 1, 'سكر'),
    ('jam-cream-honey', 3, 'ليمون'),
    ('jam-cream-honey', 5, 'قشطة'),
    ('jam-cream-honey', 5, 'عسل')
) as v (dish_id, pos, name)
join cook_step s on s.dish_id = v.dish_id and s.sort_order = v.pos
join ingredient i on i.name = v.name
where v.dish_id in (select id from v20_new_dish)
on conflict do nothing;

-- Every new dish must have all its ingredients (a misspelt name would drop one silently).
do $$
declare
    missing int;
begin
    select count(*) into missing
    from v20_new_dish n
    where (select count(*) from dish_ingredient di where di.dish_id = n.id) = 0
       or (select count(*) from cook_step cs where cs.dish_id = n.id) = 0;
    if missing > 0 then
        raise exception 'V20: % new dishes have no ingredients or steps', missing;
    end if;
end $$;

drop table v20_new_dish;
