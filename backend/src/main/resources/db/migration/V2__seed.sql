-- ---------------------------------------------------------------
-- Ingredients
-- ---------------------------------------------------------------
insert into ingredient (name, emoji, staple, selectable, sort_order) values
    ('فراخ',        '🍗', false, true,  1),
    ('رز',          '🍚', false, true,  2),
    ('طماطم',       '🍅', false, true,  3),
    ('بيض',         '🥚', false, true,  4),
    ('بطاطس',       '🥔', false, true,  5),
    ('بصل',         '🧅', false, true,  6),
    ('عدس',         '🥣', false, true,  7),
    ('مكرونة',      '🍝', false, true,  8),
    ('جبنة',        '🧀', false, true,  9),
    ('كوسة',        '🥒', false, true, 10),
    ('لحمة',        '🥩', false, true, 11),
    ('زبادي',       '🥛', false, true, 12),
    ('فلفل رومي',   '🫑', false, true, 13),
    ('جزر',         '🥕', false, true, 14),
    ('ليمون',       '🍋', false, true, 15),
    ('فول',         '🫘', false, true, 16),
    -- Not shown as chips
    ('بهارات كبسة', null, false, false, 100),
    ('زيت',         null, true,  false, 101),
    ('ملح',         null, true,  false, 102),
    ('مية',         null, true,  false, 103),
    ('كمون',        null, true,  false, 104);

insert into ingredient_alias (ingredient_id, alias)
select i.id, v.alias
from (values
    ('فراخ', 'دجاج'),
    ('رز', 'أرز'),
    ('رز', 'ارز'),
    ('طماطم', 'بندورة'),
    ('بيض', 'بيضة'),
    ('بطاطس', 'بطاطا'),
    ('مكرونة', 'معكرونة'),
    ('جبنة', 'جبن'),
    ('كوسة', 'كوسا'),
    ('لحمة', 'لحم'),
    ('زبادي', 'لبن زبادي'),
    ('فلفل رومي', 'فلفل حلو'),
    ('فول', 'فول مدمس')
) as v (name, alias)
join ingredient i on i.name = v.name;

-- ---------------------------------------------------------------
-- Dishes
-- ---------------------------------------------------------------
insert into dish (id, name, subtitle, minutes, level, base_servings,
                  card_color, base_color, topping_color, card_image, hero_image) values
    ('kabsa',           'كبسة دجاج',           'طبق رئيسي · سعودي', 45, 'سهلة',      4, '#FF7A59', '#F4D9A6', '#B5652B',
        'assets/images/kabsa_bowl.png', 'assets/images/kabsa_hero.jpg'),
    ('shakshuka',       'شكشوكة',              'فطار أو عشا',       15, 'سهلة جدًا', 2, '#C8FF4D', '#E8553A', '#FFE08A', null, null),
    ('potato-tray',     'صينية بطاطس بالفراخ', 'غدا للعيلة',        60, 'متوسطة',    5, '#B9A6FF', '#F2C46D', '#9C5222', null, null),
    ('potato-omelette', 'أومليت بطاطس',        'سريع وخفيف',        20, 'سهلة',      2, '#E6F2D5', '#F7D774', '#E9B44C', null, null),
    ('lentil-soup',     'شوربة عدس',           'دافية وصحية',       30, 'سهلة',      4, '#FFD27A', '#E9A23B', '#F7E3A1', null, null),
    ('ful',             'فول مدمس',            'فطار مصري أصيل',    10, 'سهلة جدًا', 2, '#FFC46B', '#8B5A2B', '#E8C07A', null, null),
    ('pasta-tomato',    'مكرونة بالصلصة',      'غدا سريع',          25, 'سهلة',      4, '#FFB4A2', '#F2C46D', '#D9442B', null, null),
    ('zucchini-meat',   'كوسة باللحمة',        'طبيخ بيتي',         50, 'متوسطة',    4, '#9FD9A8', '#E06A3B', '#7DB46C', null, null);

insert into dish_mood (dish_id, mood) values
    ('kabsa', 'FAMILY'),
    ('shakshuka', 'FAST'), ('shakshuka', 'LIGHT'),
    ('potato-tray', 'FAMILY'),
    ('potato-omelette', 'FAST'), ('potato-omelette', 'LIGHT'),
    ('lentil-soup', 'HEALTHY'), ('lentil-soup', 'LIGHT'),
    ('ful', 'FAST'), ('ful', 'HEALTHY'),
    ('pasta-tomato', 'FAST'), ('pasta-tomato', 'FAMILY'),
    ('zucchini-meat', 'FAMILY'), ('zucchini-meat', 'HEALTHY');

insert into dish_meal (dish_id, meal) values
    ('kabsa', 'LUNCH'),
    ('shakshuka', 'BREAKFAST'), ('shakshuka', 'DINNER'),
    ('potato-tray', 'LUNCH'),
    ('potato-omelette', 'BREAKFAST'), ('potato-omelette', 'DINNER'),
    ('lentil-soup', 'LUNCH'), ('lentil-soup', 'DINNER'),
    ('ful', 'BREAKFAST'), ('ful', 'DINNER'),
    ('pasta-tomato', 'LUNCH'), ('pasta-tomato', 'DINNER'),
    ('zucchini-meat', 'LUNCH');

-- ---------------------------------------------------------------
-- Recipe ingredients
-- ---------------------------------------------------------------
insert into dish_ingredient (dish_id, ingredient_id, qty, unit, sort_order)
select v.dish_id, i.id, v.qty, v.unit, v.pos
from (values
    ('kabsa', 'فراخ', 1, 'كيلو', 1),
    ('kabsa', 'رز', 3, 'كوب', 2),
    ('kabsa', 'بصل', 2, 'حبة', 3),
    ('kabsa', 'طماطم', 2, 'حبة', 4),
    ('kabsa', 'بهارات كبسة', 2, 'ملعقة', 5),
    ('kabsa', 'زيت', 3, 'ملعقة', 6),

    ('shakshuka', 'بيض', 4, 'حبة', 1),
    ('shakshuka', 'طماطم', 3, 'حبة', 2),
    ('shakshuka', 'بصل', 1, 'حبة', 3),
    ('shakshuka', 'فلفل رومي', 1, 'حبة', 4),
    ('shakshuka', 'زيت', 2, 'ملعقة', 5),

    ('potato-tray', 'فراخ', 1, 'كيلو', 1),
    ('potato-tray', 'بطاطس', 4, 'حبة', 2),
    ('potato-tray', 'بصل', 2, 'حبة', 3),
    ('potato-tray', 'طماطم', 2, 'حبة', 4),
    ('potato-tray', 'فلفل رومي', 1, 'حبة', 5),
    ('potato-tray', 'زيت', 3, 'ملعقة', 6),

    ('potato-omelette', 'بيض', 4, 'حبة', 1),
    ('potato-omelette', 'بطاطس', 2, 'حبة', 2),
    ('potato-omelette', 'بصل', 1, 'حبة', 3),
    ('potato-omelette', 'زيت', 2, 'ملعقة', 4),

    ('lentil-soup', 'عدس', 1, 'كوب', 1),
    ('lentil-soup', 'بصل', 1, 'حبة', 2),
    ('lentil-soup', 'جزر', 1, 'حبة', 3),
    ('lentil-soup', 'ليمون', 1, 'حبة', 4),
    ('lentil-soup', 'زيت', 1, 'ملعقة', 5),

    ('ful', 'فول', 1, 'علبة', 1),
    ('ful', 'ليمون', 1, 'حبة', 2),
    ('ful', 'طماطم', 1, 'حبة', 3),
    ('ful', 'زيت', 2, 'ملعقة', 4),
    ('ful', 'كمون', 1, 'معلقة صغيرة', 5),

    ('pasta-tomato', 'مكرونة', 500, 'جرام', 1),
    ('pasta-tomato', 'طماطم', 4, 'حبة', 2),
    ('pasta-tomato', 'بصل', 1, 'حبة', 3),
    ('pasta-tomato', 'جبنة', 100, 'جرام', 4),
    ('pasta-tomato', 'زيت', 2, 'ملعقة', 5),

    ('zucchini-meat', 'لحمة', 500, 'جرام', 1),
    ('zucchini-meat', 'كوسة', 6, 'حبة', 2),
    ('zucchini-meat', 'طماطم', 3, 'حبة', 3),
    ('zucchini-meat', 'بصل', 1, 'حبة', 4),
    ('zucchini-meat', 'زيت', 2, 'ملعقة', 5)
) as v (dish_id, name, qty, unit, pos)
join ingredient i on i.name = v.name;

-- ---------------------------------------------------------------
-- Cook steps
-- ---------------------------------------------------------------
insert into cook_step (dish_id, sort_order, instruction, seconds) values
    ('kabsa', 1, 'قطّع البصل شرائح رفيعة، والطماطم مكعبات صغيرة.', 300),
    ('kabsa', 2, 'حمّر البصل في الزيت لحد ما يدهب، وبعدين ضيف الفراخ وقلّبها.', 510),
    ('kabsa', 3, 'ضيف الطماطم وبهارات الكبسة، وقلّب دقيقتين.', 120),
    ('kabsa', 4, 'غطّي الفراخ بالمية وسيبها تغلي على نار متوسطة.', 1500),
    ('kabsa', 5, 'شيل الفراخ، وضيف الرز المغسول على المرق.', 60),
    ('kabsa', 6, 'سيب الرز على نار هادية لحد ما يستوي، وقدّمه مع الفراخ.', 1200),

    ('shakshuka', 1, 'قطّع البصل والفلفل والطماطم مكعبات صغيرة.', 0),
    ('shakshuka', 2, 'شوّح البصل والفلفل في الزيت لحد ما يدبلوا.', 240),
    ('shakshuka', 3, 'ضيف الطماطم والملح وسيبها تتسبك.', 300),
    ('shakshuka', 4, 'اكسر البيض فوق الصلصة وغطّي الطاسة لحد ما يستوي.', 240),

    ('potato-tray', 1, 'سخّن الفرن على ٢٠٠ درجة.', 600),
    ('potato-tray', 2, 'قطّع البطاطس والبصل والفلفل شرائح، وتبّل الفراخ.', 0),
    ('potato-tray', 3, 'رصّ الخضار والفراخ في صينية وضيف الطماطم المهروسة.', 0),
    ('potato-tray', 4, 'دخّل الصينية الفرن لحد ما الفراخ تستوي وتحمّر.', 2700),

    ('potato-omelette', 1, 'قطّع البطاطس مكعبات صغيرة والبصل مفروم.', 0),
    ('potato-omelette', 2, 'اقلي البطاطس والبصل في الزيت لحد ما يطروا.', 480),
    ('potato-omelette', 3, 'اخفق البيض بالملح وصبّه على البطاطس.', 0),
    ('potato-omelette', 4, 'غطّي الطاسة على نار هادية لحد ما الأومليت يتماسك.', 300),

    ('lentil-soup', 1, 'اغسل العدس، وقطّع البصل والجزر.', 0),
    ('lentil-soup', 2, 'شوّح البصل والجزر في الزيت.', 180),
    ('lentil-soup', 3, 'ضيف العدس و٥ أكواب مية وسيبه يغلي لحد ما يستوي.', 1200),
    ('lentil-soup', 4, 'اضربه في الخلاط وقدّمه مع الليمون.', 0),

    ('ful', 1, 'سخّن الفول في حلة صغيرة مع شوية مية.', 300),
    ('ful', 2, 'اهرس الفول وضيف الليمون والكمون والملح.', 0),
    ('ful', 3, 'قطّع الطماطم مكعبات وزيّن بيها، وضيف الزيت على الوش.', 0),

    ('pasta-tomato', 1, 'اسلق المكرونة في مية مغلية بملح.', 600),
    ('pasta-tomato', 2, 'شوّح البصل في الزيت وضيف الطماطم المهروسة وسيبها تتسبك.', 480),
    ('pasta-tomato', 3, 'قلّب المكرونة في الصلصة ورش الجبنة على الوش.', 0),

    ('zucchini-meat', 1, 'حمّر اللحمة مع البصل في الزيت.', 600),
    ('zucchini-meat', 2, 'ضيف الطماطم المهروسة وكوب مية.', 300),
    ('zucchini-meat', 3, 'ضيف الكوسة مقطّعة وسيبها تستوي على نار هادية.', 1500);

insert into cook_step_ingredient (step_id, ingredient_id)
select s.id, i.id
from (values
    ('kabsa', 1, 'بصل'), ('kabsa', 1, 'طماطم'),
    ('kabsa', 2, 'بصل'), ('kabsa', 2, 'زيت'), ('kabsa', 2, 'فراخ'),
    ('kabsa', 3, 'طماطم'), ('kabsa', 3, 'بهارات كبسة'),
    ('kabsa', 4, 'فراخ'), ('kabsa', 4, 'مية'),
    ('kabsa', 5, 'رز'),
    ('kabsa', 6, 'رز'), ('kabsa', 6, 'فراخ'),

    ('shakshuka', 1, 'بصل'), ('shakshuka', 1, 'فلفل رومي'), ('shakshuka', 1, 'طماطم'),
    ('shakshuka', 2, 'بصل'), ('shakshuka', 2, 'فلفل رومي'), ('shakshuka', 2, 'زيت'),
    ('shakshuka', 3, 'طماطم'), ('shakshuka', 3, 'ملح'),
    ('shakshuka', 4, 'بيض'),

    ('potato-tray', 2, 'بطاطس'), ('potato-tray', 2, 'بصل'), ('potato-tray', 2, 'فراخ'),
    ('potato-tray', 3, 'فراخ'), ('potato-tray', 3, 'طماطم'),
    ('potato-tray', 4, 'فراخ'), ('potato-tray', 4, 'بطاطس'),

    ('potato-omelette', 1, 'بطاطس'), ('potato-omelette', 1, 'بصل'),
    ('potato-omelette', 2, 'بطاطس'), ('potato-omelette', 2, 'بصل'), ('potato-omelette', 2, 'زيت'),
    ('potato-omelette', 3, 'بيض'), ('potato-omelette', 3, 'ملح'),
    ('potato-omelette', 4, 'بيض'),

    ('lentil-soup', 1, 'عدس'), ('lentil-soup', 1, 'بصل'), ('lentil-soup', 1, 'جزر'),
    ('lentil-soup', 2, 'بصل'), ('lentil-soup', 2, 'جزر'), ('lentil-soup', 2, 'زيت'),
    ('lentil-soup', 3, 'عدس'), ('lentil-soup', 3, 'مية'),
    ('lentil-soup', 4, 'ليمون'),

    ('ful', 1, 'فول'), ('ful', 1, 'مية'),
    ('ful', 2, 'فول'), ('ful', 2, 'ليمون'), ('ful', 2, 'كمون'),
    ('ful', 3, 'طماطم'), ('ful', 3, 'زيت'),

    ('pasta-tomato', 1, 'مكرونة'), ('pasta-tomato', 1, 'مية'), ('pasta-tomato', 1, 'ملح'),
    ('pasta-tomato', 2, 'بصل'), ('pasta-tomato', 2, 'زيت'), ('pasta-tomato', 2, 'طماطم'),
    ('pasta-tomato', 3, 'مكرونة'), ('pasta-tomato', 3, 'جبنة'),

    ('zucchini-meat', 1, 'لحمة'), ('zucchini-meat', 1, 'بصل'), ('zucchini-meat', 1, 'زيت'),
    ('zucchini-meat', 2, 'طماطم'), ('zucchini-meat', 2, 'مية'),
    ('zucchini-meat', 3, 'كوسة')
) as v (dish_id, pos, name)
join cook_step s on s.dish_id = v.dish_id and s.sort_order = v.pos
join ingredient i on i.name = v.name;
