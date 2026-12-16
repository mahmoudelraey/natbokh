-- A new kind of meal, DESSERT (حلو), with 18 Egyptian sweets. Two sweet breakfasts we
-- already had (بليلة، فطير بالعسل) are listed there too.
-- The sweets have no photo yet: the app draws a plate until one is added.
-- Safe on a database where the admin already added dishes: a dish whose id or name already
-- exists is skipped, together with its ingredients and steps.

alter table dish_meal drop constraint dish_meal_meal_check;
alter table dish_meal add constraint dish_meal_meal_check
    check (meal in ('BREAKFAST', 'LUNCH', 'DINNER', 'DESSERT'));

insert into dish_meal (dish_id, meal)
select id, 'DESSERT' from dish where name in ('بليلة', 'فطير بالعسل')
on conflict do nothing;

-- ---------------------------------------------------------------
-- Ingredients these recipes need that we didn't have
-- ---------------------------------------------------------------
insert into ingredient (name, emoji, staple, selectable, sort_order, category) values
    ('برتقال', '🍊', false, true, 239, 'VEGETABLES'),
    ('تفاح', '🍎', false, true, 240, 'VEGETABLES'),
    ('زبيب', '🍇', false, true, 241, 'VEGETABLES'),
    ('سميد', '🌾', false, true, 525, 'STARCHES'),
    ('كنافة', '🍮', false, true, 526, 'STARCHES'),
    ('قطايف', '🥞', false, true, 527, 'STARCHES'),
    ('كسكسي', '🍚', false, true, 528, 'STARCHES'),
    ('نشا', '🥣', false, true, 529, 'STARCHES'),
    ('جوز هند', '🥥', false, true, 734, 'SPICES'),
    ('كاكاو', '🍫', false, true, 735, 'SPICES'),
    ('فانيليا', '🧂', false, true, 736, 'SPICES'),
    ('بيكنج بودر', '🧂', false, true, 737, 'SPICES'),
    ('سكر بودرة', '🍚', false, true, 738, 'SPICES')
on conflict (name) do nothing;

insert into ingredient_alias (ingredient_id, alias)
select i.id, v.alias
from (values
    ('برتقال', 'برتقان'),
    ('سميد', 'سميد بسبوسة'),
    ('كنافة', 'كنافه'),
    ('كسكسي', 'كسكس'),
    ('نشا', 'نشا ذرة'),
    ('جوز هند', 'جوز الهند'),
    ('فانيليا', 'فانيلا'),
    ('بيكنج بودر', 'باكنج بودر'),
    ('بيكنج بودر', 'بيكنج باودر')
) as v (name, alias)
join ingredient i on i.name = v.name
on conflict do nothing;

-- ---------------------------------------------------------------
-- Which dishes are new on this database
-- ---------------------------------------------------------------
create temporary table v21_new_dish (id varchar(60) primary key);

insert into v21_new_dish (id)
select v.id
from (values
    ('rice-pudding', 'رز بلبن'),
    ('om-ali', 'أم علي'),
    ('basbousa', 'بسبوسة'),
    ('kunafa-cream', 'كنافة بالقشطة'),
    ('qatayef', 'قطايف بالمكسرات'),
    ('mahalabia', 'مهلبية'),
    ('luqmat-alqadi', 'لقمة القاضي'),
    ('balah-elsham', 'بلح الشام'),
    ('baklava', 'بقلاوة'),
    ('kahk', 'كحك العيد'),
    ('ghorayeba', 'غريبة'),
    ('orange-cake', 'كيكة البرتقال'),
    ('chocolate-cake', 'كيكة الشوكولاتة'),
    ('creme-caramel', 'كريم كراميل'),
    ('zeinab-fingers', 'صوابع زينب'),
    ('sweet-couscous', 'كسكسي بالسكر'),
    ('ashoura', 'عاشورا'),
    ('fruit-salad', 'سلطة فواكه')
) as v (id, name)
where not exists (select 1 from dish d where d.id = v.id or d.name = v.name);

-- ---------------------------------------------------------------
-- Dishes
-- ---------------------------------------------------------------
insert into dish (id, name, subtitle, minutes, level, base_servings,
                  card_color, base_color, topping_color)
select v.*
from (values
    ('rice-pudding', 'رز بلبن', 'كريمي وطري زي بتاع اللبّان', 55, 'سهلة', 6, '#FF7A59', '#F4EBD9', '#E8C07A'),
    ('om-ali', 'أم علي', 'رقاق باللبن والمكسرات من الفرن', 40, 'سهلة', 6, '#C8FF4D', '#F7E3A1', '#E9B44C'),
    ('basbousa', 'بسبوسة', 'بالسمنة والشربات', 75, 'متوسطة', 10, '#B9A6FF', '#8B5A2B', '#E8C07A'),
    ('kunafa-cream', 'كنافة بالقشطة', 'مقرمشة من برّه وكريمي من جوّه', 60, 'متوسطة', 8, '#E6F2D5', '#E06A3B', '#F7D774'),
    ('qatayef', 'قطايف بالمكسرات', 'مقلية ومسقية شربات', 45, 'متوسطة', 6, '#FFD27A', '#8B5A2B', '#E8C07A'),
    ('mahalabia', 'مهلبية', 'ناعمة وخفيفة، بتتاكل ساقعة', 135, 'سهلة جدًا', 4, '#FFC46B', '#F4EBD9', '#E8C07A'),
    ('luqmat-alqadi', 'لقمة القاضي', 'زلابية مقرمشة بالشربات', 100, 'متوسطة', 6, '#FFB4A2', '#F2C46D', '#E9A23B'),
    ('balah-elsham', 'بلح الشام', 'مقرمش من برّه وطري من جوّه', 60, 'صعبة', 6, '#9FD9A8', '#E06A3B', '#F7D774'),
    ('baklava', 'بقلاوة', 'جلاش بالمكسرات والشربات', 65, 'متوسطة', 12, '#FF7A59', '#F2C46D', '#E9A23B'),
    ('kahk', 'كحك العيد', 'ناعم وبيدوب في البق', 110, 'متوسطة', 15, '#C8FF4D', '#F7E3A1', '#E9B44C'),
    ('ghorayeba', 'غريبة', 'تلات مكونات وبتدوب في البق', 45, 'سهلة', 10, '#B9A6FF', '#F7E3A1', '#E9B44C'),
    ('orange-cake', 'كيكة البرتقال', 'هشّة وريحتها تملا البيت', 60, 'سهلة', 10, '#E6F2D5', '#E06A3B', '#F7D774'),
    ('chocolate-cake', 'كيكة الشوكولاتة', 'كيكة كاكاو بيتي', 60, 'سهلة', 10, '#FFD27A', '#8B5A2B', '#E8C07A'),
    ('creme-caramel', 'كريم كراميل', 'بالبيض واللبن، بيتاكل ساقع', 300, 'متوسطة', 6, '#FFC46B', '#F2C46D', '#E9A23B'),
    ('zeinab-fingers', 'صوابع زينب', 'سميد ودقيق مقليين ومسقيين شربات', 75, 'متوسطة', 8, '#FFB4A2', '#8B5A2B', '#E8C07A'),
    ('sweet-couscous', 'كسكسي بالسكر', 'بالسمنة والسكر والمكسرات', 25, 'سهلة جدًا', 4, '#9FD9A8', '#F7E3A1', '#E9B44C'),
    ('ashoura', 'عاشورا', 'قمح باللبن والمكسرات', 100, 'سهلة', 8, '#FF7A59', '#F4EBD9', '#E8C07A'),
    ('fruit-salad', 'سلطة فواكه', 'منعشة ومن غير سكر أبيض', 15, 'سهلة جدًا', 4, '#C8FF4D', '#D9442B', '#F2C46D')
) as v (id, name, subtitle, minutes, level, base_servings, card_color, base_color, topping_color)
where v.id in (select id from v21_new_dish);

insert into dish_mood (dish_id, mood)
select v.dish_id, v.mood
from (values
    ('rice-pudding', 'FAMILY'),
    ('rice-pudding', 'LIGHT'),
    ('om-ali', 'FAMILY'),
    ('basbousa', 'FAMILY'),
    ('kunafa-cream', 'FAMILY'),
    ('qatayef', 'FAMILY'),
    ('mahalabia', 'LIGHT'),
    ('mahalabia', 'FAMILY'),
    ('luqmat-alqadi', 'FAMILY'),
    ('balah-elsham', 'FAMILY'),
    ('baklava', 'FAMILY'),
    ('kahk', 'FAMILY'),
    ('ghorayeba', 'FAMILY'),
    ('orange-cake', 'FAMILY'),
    ('chocolate-cake', 'FAMILY'),
    ('creme-caramel', 'FAMILY'),
    ('creme-caramel', 'LIGHT'),
    ('zeinab-fingers', 'FAMILY'),
    ('sweet-couscous', 'FAST'),
    ('sweet-couscous', 'FAMILY'),
    ('ashoura', 'FAMILY'),
    ('ashoura', 'HEALTHY'),
    ('fruit-salad', 'FAST'),
    ('fruit-salad', 'LIGHT'),
    ('fruit-salad', 'HEALTHY'),
    ('fruit-salad', 'FAMILY')
) as v (dish_id, mood)
where v.dish_id in (select id from v21_new_dish);

insert into dish_meal (dish_id, meal)
select v.dish_id, v.meal
from (values
    ('rice-pudding', 'DESSERT'),
    ('om-ali', 'DESSERT'),
    ('basbousa', 'DESSERT'),
    ('kunafa-cream', 'DESSERT'),
    ('qatayef', 'DESSERT'),
    ('mahalabia', 'DESSERT'),
    ('luqmat-alqadi', 'DESSERT'),
    ('balah-elsham', 'DESSERT'),
    ('baklava', 'DESSERT'),
    ('kahk', 'DESSERT'),
    ('ghorayeba', 'DESSERT'),
    ('orange-cake', 'DESSERT'),
    ('chocolate-cake', 'DESSERT'),
    ('creme-caramel', 'DESSERT'),
    ('zeinab-fingers', 'DESSERT'),
    ('sweet-couscous', 'DESSERT'),
    ('ashoura', 'DESSERT'),
    ('fruit-salad', 'DESSERT')
) as v (dish_id, meal)
where v.dish_id in (select id from v21_new_dish);

-- ---------------------------------------------------------------
-- Recipe ingredients
-- ---------------------------------------------------------------
insert into dish_ingredient (dish_id, ingredient_id, qty, unit, sort_order)
select v.dish_id, i.id, v.qty, v.unit, v.pos
from (values
    ('rice-pudding', 'رز', 0.75, 'كوب', 1),
    ('rice-pudding', 'لبن', 1.5, 'لتر', 2),
    ('rice-pudding', 'سكر', 0.75, 'كوب', 3),
    ('rice-pudding', 'نشا', 1, 'ملعقة', 4),
    ('rice-pudding', 'فانيليا', 1, 'معلقة صغيرة', 5),
    ('rice-pudding', 'مكسرات', 2, 'ملعقة', 6),
    ('om-ali', 'رقاق', 6, 'رغيف', 1),
    ('om-ali', 'لبن', 1, 'لتر', 2),
    ('om-ali', 'سكر', 0.5, 'كوب', 3),
    ('om-ali', 'قشطة', 1, 'علبة', 4),
    ('om-ali', 'مكسرات', 0.5, 'كوب', 5),
    ('om-ali', 'زبيب', 3, 'ملعقة', 6),
    ('om-ali', 'جوز هند', 3, 'ملعقة', 7),
    ('basbousa', 'سميد', 3, 'كوب', 1),
    ('basbousa', 'سكر', 3, 'كوب', 2),
    ('basbousa', 'سمنة', 0.75, 'كوب', 3),
    ('basbousa', 'زبادي', 1, 'كوب', 4),
    ('basbousa', 'جوز هند', 0.5, 'كوب', 5),
    ('basbousa', 'بيكنج بودر', 1, 'معلقة صغيرة', 6),
    ('basbousa', 'مكسرات', 0.25, 'كوب', 7),
    ('basbousa', 'ليمون', 0.5, 'حبة', 8),
    ('kunafa-cream', 'كنافة', 500, 'جرام', 1),
    ('kunafa-cream', 'سمنة', 0.75, 'كوب', 2),
    ('kunafa-cream', 'قشطة', 2, 'علبة', 3),
    ('kunafa-cream', 'لبن', 1, 'كوب', 4),
    ('kunafa-cream', 'نشا', 2, 'ملعقة', 5),
    ('kunafa-cream', 'سكر', 2, 'كوب', 6),
    ('kunafa-cream', 'ليمون', 0.5, 'حبة', 7),
    ('kunafa-cream', 'مكسرات', 0.25, 'كوب', 8),
    ('qatayef', 'قطايف', 500, 'جرام', 1),
    ('qatayef', 'مكسرات', 1, 'كوب', 2),
    ('qatayef', 'زبيب', 0.25, 'كوب', 3),
    ('qatayef', 'جوز هند', 0.25, 'كوب', 4),
    ('qatayef', 'قرفة', 1, 'معلقة صغيرة', 5),
    ('qatayef', 'سكر', 2, 'كوب', 6),
    ('qatayef', 'ليمون', 0.5, 'حبة', 7),
    ('qatayef', 'زيت', 2, 'كوب', 8),
    ('mahalabia', 'لبن', 1, 'لتر', 1),
    ('mahalabia', 'سكر', 0.5, 'كوب', 2),
    ('mahalabia', 'نشا', 5, 'ملعقة', 3),
    ('mahalabia', 'فانيليا', 1, 'معلقة صغيرة', 4),
    ('mahalabia', 'مكسرات', 2, 'ملعقة', 5),
    ('luqmat-alqadi', 'دقيق', 2, 'كوب', 1),
    ('luqmat-alqadi', 'نشا', 2, 'ملعقة', 2),
    ('luqmat-alqadi', 'خميرة', 1, 'ملعقة', 3),
    ('luqmat-alqadi', 'سكر', 2, 'كوب', 4),
    ('luqmat-alqadi', 'ليمون', 0.5, 'حبة', 5),
    ('luqmat-alqadi', 'زيت', 3, 'كوب', 6),
    ('balah-elsham', 'دقيق', 1, 'كوب', 1),
    ('balah-elsham', 'زبدة', 2, 'ملعقة', 2),
    ('balah-elsham', 'بيض', 3, 'حبة', 3),
    ('balah-elsham', 'نشا', 1, 'ملعقة', 4),
    ('balah-elsham', 'فانيليا', 1, 'معلقة صغيرة', 5),
    ('balah-elsham', 'سكر', 2, 'كوب', 6),
    ('balah-elsham', 'ليمون', 0.5, 'حبة', 7),
    ('balah-elsham', 'زيت', 3, 'كوب', 8),
    ('baklava', 'جلاش', 500, 'جرام', 1),
    ('baklava', 'سمنة', 1, 'كوب', 2),
    ('baklava', 'مكسرات', 2, 'كوب', 3),
    ('baklava', 'قرفة', 1, 'معلقة صغيرة', 4),
    ('baklava', 'سكر', 2, 'كوب', 5),
    ('baklava', 'ليمون', 0.5, 'حبة', 6),
    ('kahk', 'دقيق', 1, 'كيلو', 1),
    ('kahk', 'سمنة', 2.5, 'كوب', 2),
    ('kahk', 'سكر بودرة', 1, 'كوب', 3),
    ('kahk', 'سمسم', 3, 'ملعقة', 4),
    ('kahk', 'خميرة', 1, 'معلقة صغيرة', 5),
    ('kahk', 'مكسرات', 1, 'كوب', 6),
    ('ghorayeba', 'سمنة', 1, 'كوب', 1),
    ('ghorayeba', 'سكر بودرة', 0.75, 'كوب', 2),
    ('ghorayeba', 'دقيق', 2.5, 'كوب', 3),
    ('ghorayeba', 'مكسرات', 0.25, 'كوب', 4),
    ('orange-cake', 'برتقال', 2, 'حبة', 1),
    ('orange-cake', 'بيض', 4, 'حبة', 2),
    ('orange-cake', 'سكر', 1.25, 'كوب', 3),
    ('orange-cake', 'زيت', 0.75, 'كوب', 4),
    ('orange-cake', 'دقيق', 2.5, 'كوب', 5),
    ('orange-cake', 'بيكنج بودر', 1, 'ملعقة', 6),
    ('orange-cake', 'فانيليا', 1, 'معلقة صغيرة', 7),
    ('chocolate-cake', 'دقيق', 2, 'كوب', 1),
    ('chocolate-cake', 'كاكاو', 0.75, 'كوب', 2),
    ('chocolate-cake', 'سكر', 1.5, 'كوب', 3),
    ('chocolate-cake', 'بيض', 3, 'حبة', 4),
    ('chocolate-cake', 'لبن', 1, 'كوب', 5),
    ('chocolate-cake', 'زيت', 0.75, 'كوب', 6),
    ('chocolate-cake', 'بيكنج بودر', 1, 'ملعقة', 7),
    ('chocolate-cake', 'فانيليا', 1, 'معلقة صغيرة', 8),
    ('creme-caramel', 'لبن', 3, 'كوب', 1),
    ('creme-caramel', 'بيض', 5, 'حبة', 2),
    ('creme-caramel', 'سكر', 1.25, 'كوب', 3),
    ('creme-caramel', 'فانيليا', 1, 'معلقة صغيرة', 4),
    ('zeinab-fingers', 'دقيق', 1.5, 'كوب', 1),
    ('zeinab-fingers', 'سميد', 0.5, 'كوب', 2),
    ('zeinab-fingers', 'سمنة', 0.25, 'كوب', 3),
    ('zeinab-fingers', 'خميرة', 1, 'معلقة صغيرة', 4),
    ('zeinab-fingers', 'سمسم', 1, 'ملعقة', 5),
    ('zeinab-fingers', 'سكر', 2, 'كوب', 6),
    ('zeinab-fingers', 'ليمون', 0.5, 'حبة', 7),
    ('zeinab-fingers', 'زيت', 3, 'كوب', 8),
    ('sweet-couscous', 'كسكسي', 2, 'كوب', 1),
    ('sweet-couscous', 'سمنة', 3, 'ملعقة', 2),
    ('sweet-couscous', 'سكر بودرة', 0.5, 'كوب', 3),
    ('sweet-couscous', 'مكسرات', 0.25, 'كوب', 4),
    ('sweet-couscous', 'زبيب', 3, 'ملعقة', 5),
    ('sweet-couscous', 'لبن', 1, 'كوب', 6),
    ('ashoura', 'قمح', 2, 'كوب', 1),
    ('ashoura', 'لبن', 1, 'لتر', 2),
    ('ashoura', 'سكر', 0.75, 'كوب', 3),
    ('ashoura', 'نشا', 3, 'ملعقة', 4),
    ('ashoura', 'فانيليا', 1, 'معلقة صغيرة', 5),
    ('ashoura', 'مكسرات', 0.5, 'كوب', 6),
    ('ashoura', 'زبيب', 0.25, 'كوب', 7),
    ('fruit-salad', 'برتقال', 3, 'حبة', 1),
    ('fruit-salad', 'تفاح', 2, 'حبة', 2),
    ('fruit-salad', 'فراولة', 250, 'جرام', 3),
    ('fruit-salad', 'عسل', 2, 'ملعقة', 4),
    ('fruit-salad', 'ليمون', 0.5, 'حبة', 5),
    ('fruit-salad', 'نعناع', 5, 'ورقة', 6)
) as v (dish_id, name, qty, unit, pos)
join ingredient i on i.name = v.name
where v.dish_id in (select id from v21_new_dish);

-- ---------------------------------------------------------------
-- Cook steps (seconds = the step's timer, 0 = none)
-- ---------------------------------------------------------------
insert into cook_step (dish_id, sort_order, instruction, seconds)
select v.dish_id, v.pos, v.instruction, v.seconds
from (values
    ('rice-pudding', 1, 'اغسل الرز وانقعه في مية.', 900),
    ('rice-pudding', 2, 'صفّيه وحطّه مع كوبين مية على نار هادية لحد ما يشرب المية.', 600),
    ('rice-pudding', 3, 'ضيف اللبن (وسيب نص كوب على جنب) وقلّب على نار هادية لحد ما الرز يستوي خالص.', 1200),
    ('rice-pudding', 4, 'ضيف السكر، ودوّب النشا في نص كوب اللبن البارد وضيفه وانت بتقلّب لحد ما يتقل.', 300),
    ('rice-pudding', 5, 'ارفعه من على النار وضيف الفانيليا، ووزّعه في أطباق وزيّنه بالمكسرات. كله دافي أو سيبه يبرد في التلاجة.', 0),
    ('om-ali', 1, 'سخّن الفرن على ٢٠٠ درجة.', 0),
    ('om-ali', 2, 'كسّر الرقاق حتت في طاجن فرن، ووزّع عليه المكسرات والزبيب والجوز هند.', 0),
    ('om-ali', 3, 'اغلي اللبن مع السكر وقلّب لحد ما السكر يدوب.', 480),
    ('om-ali', 4, 'صبّ اللبن السخن على الرقاق وسيبه يشرب شوية.', 300),
    ('om-ali', 5, 'وزّع القشطة على الوش ودخّله الفرن لحد ما الوش يحمّر.', 1200),
    ('om-ali', 6, 'سيبه يهدا خمس دقايق وقدّمه سخن.', 300),
    ('basbousa', 1, 'اعمل الشربات: اغلي كوبين سكر مع كوب ونص مية وعصير الليمون على نار هادية، وسيبه يبرد.', 600),
    ('basbousa', 2, 'سخّن الفرن على ١٨٠ درجة وادهن صينية سمنة.', 0),
    ('basbousa', 3, 'بسّ السميد مع كوب السكر الباقي والجوز هند والبيكنج بودر والسمنة السايحة بصوابعك من غير عجن.', 0),
    ('basbousa', 4, 'ضيف الزبادي وقلّب خفيف، وافرد الخليط في الصينية وسيبه يرتاح.', 900),
    ('basbousa', 5, 'قطّعها بالسكينة وحط مكسرات على كل حتة، واخبزها لحد ما الوش يحمّر.', 2100),
    ('basbousa', 6, 'صبّ الشربات البارد عليها أول ما تطلع من الفرن، وسيبها تشربه.', 600),
    ('kunafa-cream', 1, 'اعمل الشربات: اغلي السكر مع كوب مية وعصير الليمون على نار هادية، وسيبه يبرد.', 600),
    ('kunafa-cream', 2, 'دوّب النشا في اللبن البارد، وقلّبه على النار لحد ما يتقل، وبعد ما يهدا اخلطه مع القشطة.', 300),
    ('kunafa-cream', 3, 'سخّن الفرن على ٢٠٠ درجة. قطّع الكنافة وافركها بالسمنة السايحة كويس.', 0),
    ('kunafa-cream', 4, 'اكبس نص الكنافة في الصينية، وافرد الحشوة بعيد عن الحرف، وغطّيها بالباقي واضغط خفيف.', 0),
    ('kunafa-cream', 5, 'اخبزها لحد ما الوش والقاع يحمّروا.', 2100),
    ('kunafa-cream', 6, 'اقلبها وصبّ عليها الشربات البارد، ورش المكسرات وقدّمها سخنة.', 0),
    ('qatayef', 1, 'اعمل الشربات: اغلي السكر مع كوب مية وعصير الليمون على نار هادية، وسيبه يبرد.', 600),
    ('qatayef', 2, 'اخلط المكسرات المجروشة مع الزبيب والجوز هند والقرفة.', 0),
    ('qatayef', 3, 'حط معلقة حشو في كل حبة قطايف على الناحية اللي مش محمّرة، واقفلها نص دايرة واضغط على الحرف كويس.', 0),
    ('qatayef', 4, 'سخّن الزيت على نار متوسطة واقلي القطايف على دفعات لحد ما تحمّر من الناحيتين.', 480),
    ('qatayef', 5, 'نزّلها في الشربات دقيقة وهي سخنة، وصفّيها وقدّمها.', 60),
    ('mahalabia', 1, 'دوّب النشا في كوب لبن بارد لحد ما مايبقاش فيه كتل.', 0),
    ('mahalabia', 2, 'سخّن باقي اللبن مع السكر على نار هادية لحد ما يقرب يغلي.', 360),
    ('mahalabia', 3, 'ضيف النشا وانت بتقلّب من غير ما توقف لحد ما المهلبية تتقل وتبقبق.', 300),
    ('mahalabia', 4, 'ارفعها من على النار وضيف الفانيليا، وصبّها في كاسات.', 0),
    ('mahalabia', 5, 'سيبها تبرد في التلاجة، وزيّنها بالمكسرات.', 7200),
    ('luqmat-alqadi', 1, 'اخلط الدقيق والنشا والخميرة مع رشة ملح، وضيف كوب ونص مية دافية واضرب لحد ما تبقى عجينة سايلة تقيلة.', 0),
    ('luqmat-alqadi', 2, 'غطّي العجينة وسيبها في مكان دافي لحد ما حجمها يتضاعف.', 3600),
    ('luqmat-alqadi', 3, 'اغلي السكر مع كوب مية وعصير الليمون على نار هادية، وسيب الشربات يبرد.', 600),
    ('luqmat-alqadi', 4, 'سخّن الزيت، وخد من العجينة بمعلقة مدهونة زيت ونزّل كور صغيرة، وقلّبها لحد ما تحمّر.', 900),
    ('luqmat-alqadi', 5, 'صفّيها وانزل بيها وهي سخنة في الشربات البارد شوية، وقدّمها على طول عشان تفضل مقرمشة.', 60),
    ('balah-elsham', 1, 'اعمل الشربات: اغلي السكر مع كوب مية وعصير الليمون على نار هادية، وسيبه يبرد.', 600),
    ('balah-elsham', 2, 'اغلي كوب مية مع الزبدة ورشة ملح، ونزّل الدقيق والنشا مرة واحدة وقلّب لحد ما العجينة تلمّ وتسيب الحلة.', 180),
    ('balah-elsham', 3, 'سيب العجينة تهدا خالص.', 900),
    ('balah-elsham', 4, 'ضيف البيض واحدة واحدة مع الفانيليا واعجن لحد ما تبقى ناعمة، وحطّها في كيس حلواني ببلبلة نجمة.', 0),
    ('balah-elsham', 5, 'نزّل صوابع في الزيت وهو لسه دافي وعلّي النار بالتدريج، وقلّبهم لحد ما يحمّروا.', 900),
    ('balah-elsham', 6, 'صفّيهم ونزّلهم في الشربات البارد وهم سخنين، وبعدين صفّيهم.', 120),
    ('baklava', 1, 'اعمل الشربات: اغلي السكر مع كوب مية وعصير الليمون على نار هادية، وسيبه يبرد.', 600),
    ('baklava', 2, 'اجرش المكسرات واخلطها مع القرفة، وسخّن الفرن على ١٨٠ درجة.', 0),
    ('baklava', 3, 'افرد نص ورق الجلاش في الصينية وادهن سمنة سايحة بين كل ورقتين.', 0),
    ('baklava', 4, 'وزّع المكسرات، وكمّل باقي الورق بالسمنة، وقطّعها بسكينة حامية للآخر.', 0),
    ('baklava', 5, 'اخبزها لحد ما تبقى دهبي ومورّقة.', 2400),
    ('baklava', 6, 'صبّ الشربات البارد عليها وهي سخنة، وسيبها تشربه قبل ما تقدّمها.', 600),
    ('kahk', 1, 'حمّص السمسم على نار هادية وسيبه يبرد، واخلطه مع الدقيق ونص كوب من السكر بودرة.', 180),
    ('kahk', 2, 'صبّ السمنة السايحة الدافية وبسّ الدقيق بإيدك لحد ما يتشرّبها كله.', 600),
    ('kahk', 3, 'دوّب الخميرة في نص كوب مية دافية، وضيفها ولمّ العجينة من غير عجن كتير، وسيبها ترتاح.', 2700),
    ('kahk', 4, 'كوّر حتت صغيرة واحشيها مكسرات، ونقّشها بالمنقاش.', 0),
    ('kahk', 5, 'اخبزها على ١٨٠ درجة لحد ما القاع يحمّر والوش يفضل فاتح.', 1080),
    ('kahk', 6, 'سيبها تبرد خالص قبل ما تلمسها، وبعدين رشّها بباقي السكر البودرة.', 1200),
    ('ghorayeba', 1, 'اضرب السمنة (مجمّدة مش سايحة) مع السكر بودرة لحد ما تبيضّ وتبقى زي الكريمة.', 480),
    ('ghorayeba', 2, 'ضيف الدقيق بالتدريج ولمّ العجينة لحد ما تبقى طرية ومش بتلزق، وسيبها ترتاح في التلاجة.', 900),
    ('ghorayeba', 3, 'سخّن الفرن على ١٦٠ درجة، وكوّر العجينة صغيرة وحط على كل واحدة حتة مكسرات.', 0),
    ('ghorayeba', 4, 'اخبزها على نار هادية، والوش لازم يفضل أبيض.', 900),
    ('ghorayeba', 5, 'سيبها تبرد خالص في الصينية قبل ما تشيلها عشان متتكسرش.', 0),
    ('orange-cake', 1, 'سخّن الفرن على ١٨٠ درجة، وادهن قالب زيت ورشّه دقيق.', 0),
    ('orange-cake', 2, 'ابشر قشر البرتقال واعصره لحد ما يبقى عندك كوب عصير.', 0),
    ('orange-cake', 3, 'اضرب البيض مع السكر والفانيليا لحد ما يفتح لونه ويتنفش.', 300),
    ('orange-cake', 4, 'ضيف الزيت والعصير والبشر، وبعدهم الدقيق والبيكنج بودر وقلّب على قد ما يختفي الدقيق.', 0),
    ('orange-cake', 5, 'صبّ الخليط في القالب واخبزه من غير ما تفتح الفرن أول نص ساعة، لحد ما السكينة تطلع نضيفة.', 2400),
    ('orange-cake', 6, 'سيب الكيكة تهدا في القالب قبل ما تقلبها.', 600),
    ('chocolate-cake', 1, 'سخّن الفرن على ١٨٠ درجة، وادهن قالب زيت ورشّه كاكاو.', 0),
    ('chocolate-cake', 2, 'انخل الدقيق مع الكاكاو والبيكنج بودر ورشة ملح.', 0),
    ('chocolate-cake', 3, 'اضرب البيض مع السكر والفانيليا، وبعدين ضيف الزيت واللبن.', 240),
    ('chocolate-cake', 4, 'ضيف الدقيق بالكاكاو على مرتين وقلّب بالراحة لحد ما يتخلطوا.', 0),
    ('chocolate-cake', 5, 'اخبزها لحد ما تغرز سكينة في النص وتطلع نضيفة.', 2100),
    ('chocolate-cake', 6, 'سيبها تبرد قبل ما تقلبها وتقطّعها.', 900),
    ('creme-caramel', 1, 'سيّح نص كوب سكر على نار هادية من غير تقليب لحد ما يبقى لونه عسلي، وصبّه بسرعة في قاع القالب. خد بالك، الكراميل سخن جدًا.', 420),
    ('creme-caramel', 2, 'دفّي اللبن مع باقي السكر لحد ما يدوب، من غير ما يغلي.', 180),
    ('creme-caramel', 3, 'اخفق البيض مع الفانيليا بالراحة، وضيف اللبن الدافي شوية شوية وانت بتقلّب، وصفّي الخليط في القالب.', 0),
    ('creme-caramel', 4, 'غطّي القالب وحطّه في صينية فيها مية سخنة لنصه، واخبزه على ١٦٠ درجة لحد ما يتماسك.', 3000),
    ('creme-caramel', 5, 'سيبه يبرد، وحطّه في التلاجة.', 14400),
    ('creme-caramel', 6, 'لفّ سكينة على الحرف واقلبه في طبق.', 0),
    ('zeinab-fingers', 1, 'اعمل الشربات: اغلي السكر مع كوب مية وعصير الليمون على نار هادية، وسيبه يبرد.', 600),
    ('zeinab-fingers', 2, 'بسّ الدقيق والسميد والسمسم والخميرة مع السمنة السايحة.', 0),
    ('zeinab-fingers', 3, 'ضيف نص كوب مية دافية بالتدريج لحد ما العجينة تلمّ وتبقى طرية، وغطّيها ترتاح.', 1800),
    ('zeinab-fingers', 4, 'خد حتة قد صباعك واضغطها على مبشرة أو شوكة عشان تاخد النقشة، ولفّها.', 0),
    ('zeinab-fingers', 5, 'اقليها في زيت متوسط السخونة على دفعات لحد ما تحمّر.', 720),
    ('zeinab-fingers', 6, 'نزّلها سخنة في الشربات البارد، وصفّيها.', 120),
    ('sweet-couscous', 1, 'حط الكسكسي في طبق مع رشة ملح، وصبّ عليه كوبين مية مغلية وغطّيه.', 600),
    ('sweet-couscous', 2, 'فكّكه بالشوكة وضيف السمنة وهو سخن لحد ما كل الحبات تتغلّف.', 0),
    ('sweet-couscous', 3, 'قلّب معاه الزبيب ونص السكر بودرة.', 0),
    ('sweet-couscous', 4, 'غرّفه ورش عليه باقي السكر والمكسرات، وقدّم معاه اللبن الدافي للي يحب.', 0),
    ('ashoura', 1, 'انقع القمح من بالليل، وصفّيه واسلقه في مية جديدة لحد ما يفتّح ويطرى.', 3600),
    ('ashoura', 2, 'صفّي المية الزيادة، وضيف اللبن (وسيب نص كوب) والسكر والزبيب وسيبه على نار هادية.', 900),
    ('ashoura', 3, 'دوّب النشا في نص كوب اللبن البارد، وضيفه وقلّب لحد ما يتقل.', 300),
    ('ashoura', 4, 'ارفعها من على النار وضيف الفانيليا، ووزّعها في أطباق.', 0),
    ('ashoura', 5, 'زيّنها بالمكسرات وقدّمها دافية أو ساقعة.', 0),
    ('fruit-salad', 1, 'اغسل الفاكهة كويس، واعصر حبة برتقال وقشّر الباقي وقطّعه.', 0),
    ('fruit-salad', 2, 'قطّع التفاح مكعبات واعصر عليه الليمون عشان ميسمرّش.', 0),
    ('fruit-salad', 3, 'قطّع الفراولة وضيفها مع البرتقال.', 0),
    ('fruit-salad', 4, 'اخلط العسل مع عصير البرتقال وصبّه على الفاكهة وقلّب بالراحة.', 0),
    ('fruit-salad', 5, 'زيّنها بالنعناع وقدّمها ساقعة.', 0)
) as v (dish_id, pos, instruction, seconds)
where v.dish_id in (select id from v21_new_dish);

insert into cook_step_ingredient (step_id, ingredient_id)
select s.id, i.id
from (values
    ('rice-pudding', 1, 'رز'),
    ('rice-pudding', 1, 'مية'),
    ('rice-pudding', 2, 'مية'),
    ('rice-pudding', 3, 'لبن'),
    ('rice-pudding', 4, 'سكر'),
    ('rice-pudding', 4, 'نشا'),
    ('rice-pudding', 5, 'فانيليا'),
    ('rice-pudding', 5, 'مكسرات'),
    ('om-ali', 2, 'رقاق'),
    ('om-ali', 2, 'مكسرات'),
    ('om-ali', 2, 'زبيب'),
    ('om-ali', 2, 'جوز هند'),
    ('om-ali', 3, 'لبن'),
    ('om-ali', 3, 'سكر'),
    ('om-ali', 5, 'قشطة'),
    ('basbousa', 1, 'سكر'),
    ('basbousa', 1, 'مية'),
    ('basbousa', 1, 'ليمون'),
    ('basbousa', 3, 'سميد'),
    ('basbousa', 3, 'جوز هند'),
    ('basbousa', 3, 'بيكنج بودر'),
    ('basbousa', 3, 'سمنة'),
    ('basbousa', 4, 'زبادي'),
    ('basbousa', 5, 'مكسرات'),
    ('kunafa-cream', 1, 'سكر'),
    ('kunafa-cream', 1, 'مية'),
    ('kunafa-cream', 1, 'ليمون'),
    ('kunafa-cream', 2, 'نشا'),
    ('kunafa-cream', 2, 'لبن'),
    ('kunafa-cream', 2, 'قشطة'),
    ('kunafa-cream', 3, 'كنافة'),
    ('kunafa-cream', 3, 'سمنة'),
    ('kunafa-cream', 6, 'مكسرات'),
    ('qatayef', 1, 'سكر'),
    ('qatayef', 1, 'مية'),
    ('qatayef', 1, 'ليمون'),
    ('qatayef', 2, 'مكسرات'),
    ('qatayef', 2, 'زبيب'),
    ('qatayef', 2, 'جوز هند'),
    ('qatayef', 2, 'قرفة'),
    ('qatayef', 3, 'قطايف'),
    ('qatayef', 4, 'زيت'),
    ('mahalabia', 1, 'نشا'),
    ('mahalabia', 1, 'لبن'),
    ('mahalabia', 2, 'سكر'),
    ('mahalabia', 4, 'فانيليا'),
    ('mahalabia', 5, 'مكسرات'),
    ('luqmat-alqadi', 1, 'دقيق'),
    ('luqmat-alqadi', 1, 'نشا'),
    ('luqmat-alqadi', 1, 'خميرة'),
    ('luqmat-alqadi', 1, 'ملح'),
    ('luqmat-alqadi', 1, 'مية'),
    ('luqmat-alqadi', 3, 'سكر'),
    ('luqmat-alqadi', 3, 'مية'),
    ('luqmat-alqadi', 3, 'ليمون'),
    ('luqmat-alqadi', 4, 'زيت'),
    ('balah-elsham', 1, 'سكر'),
    ('balah-elsham', 1, 'مية'),
    ('balah-elsham', 1, 'ليمون'),
    ('balah-elsham', 2, 'مية'),
    ('balah-elsham', 2, 'زبدة'),
    ('balah-elsham', 2, 'دقيق'),
    ('balah-elsham', 2, 'نشا'),
    ('balah-elsham', 4, 'بيض'),
    ('balah-elsham', 4, 'فانيليا'),
    ('balah-elsham', 5, 'زيت'),
    ('baklava', 1, 'سكر'),
    ('baklava', 1, 'مية'),
    ('baklava', 1, 'ليمون'),
    ('baklava', 2, 'مكسرات'),
    ('baklava', 2, 'قرفة'),
    ('baklava', 3, 'جلاش'),
    ('baklava', 3, 'سمنة'),
    ('kahk', 1, 'سمسم'),
    ('kahk', 1, 'دقيق'),
    ('kahk', 1, 'سكر بودرة'),
    ('kahk', 2, 'سمنة'),
    ('kahk', 3, 'خميرة'),
    ('kahk', 3, 'مية'),
    ('kahk', 4, 'مكسرات'),
    ('ghorayeba', 1, 'سمنة'),
    ('ghorayeba', 1, 'سكر بودرة'),
    ('ghorayeba', 2, 'دقيق'),
    ('ghorayeba', 3, 'مكسرات'),
    ('orange-cake', 2, 'برتقال'),
    ('orange-cake', 3, 'بيض'),
    ('orange-cake', 3, 'سكر'),
    ('orange-cake', 3, 'فانيليا'),
    ('orange-cake', 4, 'زيت'),
    ('orange-cake', 4, 'دقيق'),
    ('orange-cake', 4, 'بيكنج بودر'),
    ('chocolate-cake', 2, 'دقيق'),
    ('chocolate-cake', 2, 'كاكاو'),
    ('chocolate-cake', 2, 'بيكنج بودر'),
    ('chocolate-cake', 3, 'بيض'),
    ('chocolate-cake', 3, 'سكر'),
    ('chocolate-cake', 3, 'فانيليا'),
    ('chocolate-cake', 3, 'زيت'),
    ('chocolate-cake', 3, 'لبن'),
    ('creme-caramel', 1, 'سكر'),
    ('creme-caramel', 2, 'لبن'),
    ('creme-caramel', 3, 'بيض'),
    ('creme-caramel', 3, 'فانيليا'),
    ('zeinab-fingers', 1, 'سكر'),
    ('zeinab-fingers', 1, 'مية'),
    ('zeinab-fingers', 1, 'ليمون'),
    ('zeinab-fingers', 2, 'دقيق'),
    ('zeinab-fingers', 2, 'سميد'),
    ('zeinab-fingers', 2, 'سمسم'),
    ('zeinab-fingers', 2, 'خميرة'),
    ('zeinab-fingers', 2, 'سمنة'),
    ('zeinab-fingers', 3, 'مية'),
    ('zeinab-fingers', 5, 'زيت'),
    ('sweet-couscous', 1, 'كسكسي'),
    ('sweet-couscous', 1, 'مية'),
    ('sweet-couscous', 2, 'سمنة'),
    ('sweet-couscous', 3, 'زبيب'),
    ('sweet-couscous', 3, 'سكر بودرة'),
    ('sweet-couscous', 4, 'مكسرات'),
    ('sweet-couscous', 4, 'لبن'),
    ('ashoura', 1, 'قمح'),
    ('ashoura', 1, 'مية'),
    ('ashoura', 2, 'لبن'),
    ('ashoura', 2, 'سكر'),
    ('ashoura', 2, 'زبيب'),
    ('ashoura', 3, 'نشا'),
    ('ashoura', 4, 'فانيليا'),
    ('ashoura', 5, 'مكسرات'),
    ('fruit-salad', 1, 'برتقال'),
    ('fruit-salad', 2, 'تفاح'),
    ('fruit-salad', 2, 'ليمون'),
    ('fruit-salad', 3, 'فراولة'),
    ('fruit-salad', 4, 'عسل'),
    ('fruit-salad', 5, 'نعناع')
) as v (dish_id, pos, name)
join cook_step s on s.dish_id = v.dish_id and s.sort_order = v.pos
join ingredient i on i.name = v.name
where v.dish_id in (select id from v21_new_dish)
on conflict do nothing;

-- Every new dish must have all its ingredients (a misspelt name would drop one silently).
do $$
declare
    missing int;
begin
    select count(*) into missing
    from v21_new_dish n
    where (select count(*) from dish_ingredient di where di.dish_id = n.id) = 0
       or (select count(*) from cook_step cs where cs.dish_id = n.id) = 0;
    if missing > 0 then
        raise exception 'V21: % new dishes have no ingredients or steps', missing;
    end if;
end $$;

drop table v21_new_dish;
