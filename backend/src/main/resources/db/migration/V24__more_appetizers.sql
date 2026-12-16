-- 10 more appetizers (مقبلات). No photos yet: the app draws a plate until they arrive.
-- Safe on a database where the admin already added dishes: a dish whose id or name already
-- exists is skipped, together with its ingredients and steps.

-- ---------------------------------------------------------------
-- Ingredients these recipes need that we didn't have
-- ---------------------------------------------------------------
insert into ingredient (name, emoji, staple, selectable, sort_order, category) values
    ('بنجر', '🍠', false, true, 242, 'VEGETABLES'),
    ('زيتون أخضر', '🫒', false, true, 243, 'VEGETABLES'),
    ('عصفر', '🧂', false, true, 739, 'SPICES')
on conflict (name) do nothing;

insert into ingredient_alias (ingredient_id, alias)
select i.id, v.alias
from (values
    ('بنجر', 'بنجر أحمر'),
    ('زيتون أخضر', 'زيتون اخضر')
) as v (name, alias)
join ingredient i on i.name = v.name
on conflict do nothing;

-- ---------------------------------------------------------------
-- Which dishes are new on this database
-- ---------------------------------------------------------------
create temporary table v24_new_dish (id varchar(60) primary key);

insert into v24_new_dish (id)
select v.id
from (values
    ('hummus-tahini', 'حمص بالطحينة'),
    ('beet-salad', 'سلطة بنجر'),
    ('safflower-lemon', 'لمون معصفر'),
    ('pickled-turnip', 'لفت مخلل'),
    ('marinated-olives', 'زيتون متبل'),
    ('tabbouleh', 'تبولة'),
    ('fattoush', 'فتوش'),
    ('sambousak', 'سمبوسك'),
    ('onion-soup', 'شوربة بصل'),
    ('kaware-soup', 'شوربة كوارع')
) as v (id, name)
where not exists (select 1 from dish d where d.id = v.id or d.name = v.name);

-- ---------------------------------------------------------------
-- Dishes
-- ---------------------------------------------------------------
insert into dish (id, name, subtitle, minutes, level, base_servings,
                  card_color, base_color, topping_color)
select v.*
from (values
    ('hummus-tahini', 'حمص بالطحينة', 'ناعم وكريمي مع العيش السخن', 75, 'سهلة', 6, '#FF7A59', '#F7E3A1', '#E9B44C'),
    ('beet-salad', 'سلطة بنجر', 'بنجر مسلوق بالتوم والليمون', 55, 'سهلة جدًا', 4, '#C8FF4D', '#D9442B', '#F2C46D'),
    ('safflower-lemon', 'لمون معصفر', 'لمون مخلل بالعصفر، بيجهز بعد أسبوعين', 30, 'سهلة', 12, '#B9A6FF', '#F2C46D', '#E9A23B'),
    ('pickled-turnip', 'لفت مخلل', 'بمبي ومقرمش، بيجهز بعد ٥ أيام', 25, 'سهلة جدًا', 10, '#E6F2D5', '#D9442B', '#F2C46D'),
    ('marinated-olives', 'زيتون متبل', 'زيتون بالليمون والشطة والزعتر', 15, 'سهلة جدًا', 8, '#FFD27A', '#5E7D2E', '#A7C957'),
    ('tabbouleh', 'تبولة', 'بقدونس وبرغل وليمون', 30, 'سهلة', 4, '#FFC46B', '#5E7D2E', '#A7C957'),
    ('fattoush', 'فتوش', 'سلطة بالعيش المحمص والسماق', 25, 'سهلة', 4, '#FFB4A2', '#5E7D2E', '#A7C957'),
    ('sambousak', 'سمبوسك', 'محشي لحمة مفرومة ومقرمش', 75, 'متوسطة', 6, '#9FD9A8', '#E06A3B', '#F7D774'),
    ('onion-soup', 'شوربة بصل', 'بصل مكرمل وعيش بالجبنة', 60, 'سهلة', 4, '#FF7A59', '#8B5A2B', '#E8C07A'),
    ('kaware-soup', 'شوربة كوارع', 'شوربة تقيلة بالخل والتوم', 210, 'متوسطة', 6, '#C8FF4D', '#F7E3A1', '#E9B44C')
) as v (id, name, subtitle, minutes, level, base_servings, card_color, base_color, topping_color)
where v.id in (select id from v24_new_dish);

insert into dish_mood (dish_id, mood)
select v.dish_id, v.mood
from (values
    ('hummus-tahini', 'LIGHT'),
    ('hummus-tahini', 'HEALTHY'),
    ('hummus-tahini', 'FAMILY'),
    ('beet-salad', 'LIGHT'),
    ('beet-salad', 'HEALTHY'),
    ('beet-salad', 'FAMILY'),
    ('marinated-olives', 'FAST'),
    ('marinated-olives', 'LIGHT'),
    ('marinated-olives', 'FAMILY'),
    ('tabbouleh', 'FAST'),
    ('tabbouleh', 'LIGHT'),
    ('tabbouleh', 'HEALTHY'),
    ('tabbouleh', 'FAMILY'),
    ('fattoush', 'FAST'),
    ('fattoush', 'LIGHT'),
    ('fattoush', 'HEALTHY'),
    ('fattoush', 'FAMILY'),
    ('sambousak', 'FAMILY'),
    ('onion-soup', 'LIGHT'),
    ('onion-soup', 'FAMILY'),
    ('kaware-soup', 'FAMILY')
) as v (dish_id, mood)
where v.dish_id in (select id from v24_new_dish);

insert into dish_meal (dish_id, meal)
select v.dish_id, v.meal
from (values
    ('hummus-tahini', 'APPETIZER'),
    ('hummus-tahini', 'DINNER'),
    ('beet-salad', 'APPETIZER'),
    ('safflower-lemon', 'APPETIZER'),
    ('pickled-turnip', 'APPETIZER'),
    ('marinated-olives', 'APPETIZER'),
    ('tabbouleh', 'APPETIZER'),
    ('fattoush', 'APPETIZER'),
    ('sambousak', 'APPETIZER'),
    ('sambousak', 'DINNER'),
    ('onion-soup', 'APPETIZER'),
    ('onion-soup', 'DINNER'),
    ('kaware-soup', 'APPETIZER'),
    ('kaware-soup', 'LUNCH'),
    ('kaware-soup', 'DINNER')
) as v (dish_id, meal)
where v.dish_id in (select id from v24_new_dish);

-- ---------------------------------------------------------------
-- Recipe ingredients
-- ---------------------------------------------------------------
insert into dish_ingredient (dish_id, ingredient_id, qty, unit, sort_order)
select v.dish_id, i.id, v.qty, v.unit, v.pos
from (values
    ('hummus-tahini', 'حمص', 2, 'كوب', 1),
    ('hummus-tahini', 'طحينة', 0.5, 'كوب', 2),
    ('hummus-tahini', 'ليمون', 2, 'حبة', 3),
    ('hummus-tahini', 'ثوم', 2, 'فص', 4),
    ('hummus-tahini', 'كمون', 1, 'معلقة صغيرة', 5),
    ('hummus-tahini', 'بابريكا', 0.5, 'معلقة صغيرة', 6),
    ('beet-salad', 'بنجر', 4, 'حبة', 1),
    ('beet-salad', 'ثوم', 2, 'فص', 2),
    ('beet-salad', 'ليمون', 1, 'حبة', 3),
    ('beet-salad', 'خل', 1, 'ملعقة', 4),
    ('beet-salad', 'كمون', 0.5, 'معلقة صغيرة', 5),
    ('beet-salad', 'بقدونس', 0.25, 'ربطة', 6),
    ('safflower-lemon', 'ليمون', 1, 'كيلو', 1),
    ('safflower-lemon', 'عصفر', 3, 'ملعقة', 2),
    ('safflower-lemon', 'شطة', 1, 'معلقة صغيرة', 3),
    ('safflower-lemon', 'ثوم', 4, 'فص', 4),
    ('pickled-turnip', 'لفت', 1, 'كيلو', 1),
    ('pickled-turnip', 'بنجر', 1, 'حبة', 2),
    ('pickled-turnip', 'ثوم', 4, 'فص', 3),
    ('pickled-turnip', 'خل', 0.5, 'كوب', 4),
    ('marinated-olives', 'زيتون أخضر', 500, 'جرام', 1),
    ('marinated-olives', 'ليمون', 1, 'حبة', 2),
    ('marinated-olives', 'ثوم', 2, 'فص', 3),
    ('marinated-olives', 'فلفل حار', 1, 'حبة', 4),
    ('marinated-olives', 'جزر', 1, 'حبة', 5),
    ('marinated-olives', 'زعتر', 1, 'معلقة صغيرة', 6),
    ('tabbouleh', 'بقدونس', 3, 'ربطة', 1),
    ('tabbouleh', 'برغل', 0.25, 'كوب', 2),
    ('tabbouleh', 'طماطم', 3, 'حبة', 3),
    ('tabbouleh', 'بصل', 1, 'حبة', 4),
    ('tabbouleh', 'نعناع', 0.5, 'ربطة', 5),
    ('tabbouleh', 'ليمون', 2, 'حبة', 6),
    ('fattoush', 'خس', 1, 'حبة', 1),
    ('fattoush', 'طماطم', 3, 'حبة', 2),
    ('fattoush', 'خيار', 3, 'حبة', 3),
    ('fattoush', 'فلفل رومي', 1, 'حبة', 4),
    ('fattoush', 'نعناع', 0.25, 'ربطة', 5),
    ('fattoush', 'عيش شامي', 1, 'رغيف', 6),
    ('fattoush', 'ليمون', 1, 'حبة', 7),
    ('fattoush', 'خل', 1, 'ملعقة', 8),
    ('fattoush', 'سماق', 1, 'ملعقة', 9),
    ('sambousak', 'دقيق', 3, 'كوب', 1),
    ('sambousak', 'لحم مفروم', 400, 'جرام', 2),
    ('sambousak', 'بصل', 2, 'حبة', 3),
    ('sambousak', 'بقدونس', 0.25, 'ربطة', 4),
    ('sambousak', 'بهارات مشكلة', 1, 'معلقة صغيرة', 5),
    ('sambousak', 'فلفل أسود', 0.5, 'معلقة صغيرة', 6),
    ('onion-soup', 'بصل', 6, 'حبة', 1),
    ('onion-soup', 'زبدة', 3, 'ملعقة', 2),
    ('onion-soup', 'دقيق', 1, 'ملعقة', 3),
    ('onion-soup', 'ورق لورا', 1, 'ورقة', 4),
    ('onion-soup', 'فلفل أسود', 0.5, 'معلقة صغيرة', 5),
    ('onion-soup', 'توست', 4, 'شريحة', 6),
    ('onion-soup', 'جبنة موتزاريلا', 1, 'كوب', 7),
    ('kaware-soup', 'كوارع', 1, 'كيلو', 1),
    ('kaware-soup', 'بصل', 1, 'حبة', 2),
    ('kaware-soup', 'حبهان', 4, 'حبة', 3),
    ('kaware-soup', 'ورق لورا', 2, 'ورقة', 4),
    ('kaware-soup', 'فلفل أسود', 1, 'معلقة صغيرة', 5),
    ('kaware-soup', 'ثوم', 5, 'فص', 6),
    ('kaware-soup', 'خل', 2, 'ملعقة', 7),
    ('kaware-soup', 'سمنة', 1, 'ملعقة', 8),
    ('kaware-soup', 'ليمون', 1, 'حبة', 9)
) as v (dish_id, name, qty, unit, pos)
join ingredient i on i.name = v.name
where v.dish_id in (select id from v24_new_dish);

-- ---------------------------------------------------------------
-- Cook steps (seconds = the step's timer, 0 = none)
-- ---------------------------------------------------------------
insert into cook_step (dish_id, sort_order, instruction, seconds)
select v.dish_id, v.pos, v.instruction, v.seconds
from (values
    ('hummus-tahini', 1, 'انقع الحمص في مية من بالليل، وتاني يوم صفّيه واغسله.', 0),
    ('hummus-tahini', 2, 'اسلقه في مية جديدة لحد ما يبقى طري جدًا ويتهرس بين صوابعك.', 3600),
    ('hummus-tahini', 3, 'صفّيه وخلّي كوباية من مية السلق على جنب.', 0),
    ('hummus-tahini', 4, 'اضربه في الخلاط مع الطحينة وعصير الليمون والثوم والكمون ورشة ملح، وزوّد من مية السلق لحد ما ينعم.', 180),
    ('hummus-tahini', 5, 'افرده في طبق ورش عليه بابريكا وزيت، وقدّمه مع عيش سخن.', 0),
    ('beet-salad', 1, 'اغسل البنجر كويس من غير ما تقشّره، واسلقه في مية لحد ما السكينة تدخل فيه بسهولة.', 2400),
    ('beet-salad', 2, 'سيبه يهدا، وقشّره بإيدك وقطّعه مكعبات.', 300),
    ('beet-salad', 3, 'اخلط الثوم المفري مع عصير الليمون والخل والكمون وملح وزيت.', 0),
    ('beet-salad', 4, 'صبّ التتبيلة على البنجر وقلّب، ورش البقدونس المفري وقدّمها ساقعة.', 0),
    ('safflower-lemon', 1, 'اغسل برطمان إزاز بمية مغلية وسيبه ينشف خالص.', 0),
    ('safflower-lemon', 2, 'اغسل الليمون ونشّفه، واعصر ٤ حبات على جنب، وشقّ الباقي أربع من غير ما تفصله.', 0),
    ('safflower-lemon', 3, 'اخلط العصفر مع ٥ معالق كبيرة ملح والشطة والثوم المفري.', 0),
    ('safflower-lemon', 4, 'احشي كل ليمونة من الخلطة، ورصّهم في البرطمان واضغط عليهم عشان ينزّلوا ميّتهم.', 0),
    ('safflower-lemon', 5, 'صبّ عصير الليمون، وكمّل بمية مغلية ومبرّدة لحد ما يتغطى خالص، وحط معلقة زيت على الوش واقفله.', 0),
    ('safflower-lemon', 6, 'سيبه أسبوعين في مكان ضل، وبعد ما تفتحه احفظه في التلاجة. لو ظهر عليه عفن ارميه.', 0),
    ('pickled-turnip', 1, 'اغسل برطمان إزاز بمية مغلية وسيبه ينشف خالص.', 0),
    ('pickled-turnip', 2, 'اغلي لتر مية مع ٣ معالق كبيرة ملح، وسيبه يبرد خالص.', 300),
    ('pickled-turnip', 3, 'اغسل اللفت وقطّعه صوابع، وقشّر البنجر وقطّعه شرايح.', 0),
    ('pickled-turnip', 4, 'رصّ اللفت في البرطمان ووزّع بينه البنجر والثوم.', 0),
    ('pickled-turnip', 5, 'صبّ المية بالملح والخل لحد ما يغطّوا اللفت كله، واقفل البرطمان كويس.', 0),
    ('pickled-turnip', 6, 'سيبه ٥ أيام في مكان ضل، وبعد كده احفظه في التلاجة. لو ظهر عليه عفن ارميه.', 0),
    ('marinated-olives', 1, 'صفّي الزيتون من ميّته، واشطفه لو مالح زيادة.', 0),
    ('marinated-olives', 2, 'قطّع الجزر مكعبات صغيرة، والفلفل حار حلقات، ونص الليمون شرايح رفيعة.', 0),
    ('marinated-olives', 3, 'اخلط عصير نص الليمونة التاني مع الثوم المفري والزعتر و٣ معالق زيت.', 0),
    ('marinated-olives', 4, 'قلّب الزيتون والخضار في التتبيلة. كله على طول، وطعمه أحلى بعد يوم في التلاجة.', 0),
    ('tabbouleh', 1, 'اغسل البرغل (الناعم) وسيبه مع عصير الليمون لحد ما يطرى.', 900),
    ('tabbouleh', 2, 'اغسل البقدونس والنعناع ونشّفهم كويس، وافرمهم بالسكينة ناعم.', 0),
    ('tabbouleh', 3, 'قطّع الطماطم والبصل مكعبات صغيرة جدًا.', 0),
    ('tabbouleh', 4, 'اخلط كله مع البرغل وملح و٤ معالق زيت، وقدّمها على طول.', 0),
    ('fattoush', 1, 'قطّع العيش شامي مربعات، وادهنه زيت وحمّصه في الفرن لحد ما يقرمش.', 480),
    ('fattoush', 2, 'اغسل الخس والطماطم والخيار والفلفل رومي وقطّعهم حتت كبيرة، وضيف ورق النعناع.', 0),
    ('fattoush', 3, 'اخلط عصير الليمون والخل والسماق وملح و٤ معالق زيت.', 0),
    ('fattoush', 4, 'قلّب الخضار في التتبيلة، وحط العيش المحمص آخر حاجة عشان يفضل مقرمش.', 0),
    ('sambousak', 1, 'اعجن الدقيق مع ربع كوب زيت ورشة ملح وكوب مية دافية بالتدريج لحد ما العجينة تنعم، وغطّيها ترتاح.', 1800),
    ('sambousak', 2, 'شوّح البصل المفري في شوية زيت، وضيف اللحم مفروم والبهارات مشكلة والفلفل أسود لحد ما يستوي وينشف.', 720),
    ('sambousak', 3, 'ارفع الحشوة من على النار وضيف البقدونس وسيبها تبرد.', 0),
    ('sambousak', 4, 'افرد العجينة رفيعة وقطّعها دواير، وحط معلقة حشو في كل واحدة واقفلها نص دايرة بالشوكة.', 0),
    ('sambousak', 5, 'اقليها في زيت غزير متوسط السخونة على دفعات لحد ما تحمّر من الناحيتين، وصفّيها على ورق مطبخ.', 900),
    ('onion-soup', 1, 'قطّع البصل جوانح رفيعة، وسيّح الزبدة في حلة.', 0),
    ('onion-soup', 2, 'كرمل البصل على نار هادية مع رشة ملح، وقلّب كل شوية لحد ما يبقى لونه بني دهبي.', 1800),
    ('onion-soup', 3, 'رش الدقيق وقلّب دقيقة.', 60),
    ('onion-soup', 4, 'ضيف ٦ كوبايات مية سخنة (أو شوربة) والورق لورا والفلفل أسود، وسيبها تغلي على نار هادية.', 900),
    ('onion-soup', 5, 'حط الجبنة موتزاريلا على التوست ودخّله الفرن لحد ما الجبنة تسيح.', 300),
    ('onion-soup', 6, 'شيل ورق اللورا، وغرّف الشوربة وحط العيش بالجبنة على الوش.', 0),
    ('kaware-soup', 1, 'نضّف الكوارع واغسلها كويس، واسلقها في مية شوية وارمي الميّة الأولى.', 600),
    ('kaware-soup', 2, 'غطّيها بمية جديدة مع البصل والحبهان والورق لورا والفلفل أسود، وسيبها على نار هادية لحد ما تستوي خالص. شيل الريم كل شوية.', 10800),
    ('kaware-soup', 3, 'ضيف ملح، وصفّي الشوربة وخلّي الكوارع من العضم.', 0),
    ('kaware-soup', 4, 'حمّر الثوم المفري في السمنة، وأول ما يصفرّ ضيف الخل.', 120),
    ('kaware-soup', 5, 'صبّ التقلية على الشوربة ورجّع حتت الكوارع وسيبها تغلي غلوة.', 300),
    ('kaware-soup', 6, 'قدّمها سخنة مع الليمون.', 0)
) as v (dish_id, pos, instruction, seconds)
where v.dish_id in (select id from v24_new_dish);

insert into cook_step_ingredient (step_id, ingredient_id)
select s.id, i.id
from (values
    ('hummus-tahini', 1, 'حمص'),
    ('hummus-tahini', 1, 'مية'),
    ('hummus-tahini', 2, 'مية'),
    ('hummus-tahini', 4, 'طحينة'),
    ('hummus-tahini', 4, 'ليمون'),
    ('hummus-tahini', 4, 'ثوم'),
    ('hummus-tahini', 4, 'كمون'),
    ('hummus-tahini', 4, 'ملح'),
    ('hummus-tahini', 5, 'بابريكا'),
    ('hummus-tahini', 5, 'زيت'),
    ('beet-salad', 1, 'بنجر'),
    ('beet-salad', 1, 'مية'),
    ('beet-salad', 3, 'ثوم'),
    ('beet-salad', 3, 'ليمون'),
    ('beet-salad', 3, 'خل'),
    ('beet-salad', 3, 'كمون'),
    ('beet-salad', 3, 'ملح'),
    ('beet-salad', 3, 'زيت'),
    ('beet-salad', 4, 'بقدونس'),
    ('safflower-lemon', 2, 'ليمون'),
    ('safflower-lemon', 3, 'عصفر'),
    ('safflower-lemon', 3, 'ملح'),
    ('safflower-lemon', 3, 'شطة'),
    ('safflower-lemon', 3, 'ثوم'),
    ('safflower-lemon', 5, 'زيت'),
    ('pickled-turnip', 2, 'مية'),
    ('pickled-turnip', 2, 'ملح'),
    ('pickled-turnip', 3, 'لفت'),
    ('pickled-turnip', 3, 'بنجر'),
    ('pickled-turnip', 4, 'ثوم'),
    ('pickled-turnip', 5, 'خل'),
    ('marinated-olives', 1, 'زيتون أخضر'),
    ('marinated-olives', 2, 'جزر'),
    ('marinated-olives', 2, 'فلفل حار'),
    ('marinated-olives', 2, 'ليمون'),
    ('marinated-olives', 3, 'ثوم'),
    ('marinated-olives', 3, 'زعتر'),
    ('marinated-olives', 3, 'زيت'),
    ('tabbouleh', 1, 'برغل'),
    ('tabbouleh', 1, 'ليمون'),
    ('tabbouleh', 2, 'بقدونس'),
    ('tabbouleh', 2, 'نعناع'),
    ('tabbouleh', 3, 'طماطم'),
    ('tabbouleh', 3, 'بصل'),
    ('tabbouleh', 4, 'ملح'),
    ('tabbouleh', 4, 'زيت'),
    ('fattoush', 1, 'عيش شامي'),
    ('fattoush', 1, 'زيت'),
    ('fattoush', 2, 'خس'),
    ('fattoush', 2, 'طماطم'),
    ('fattoush', 2, 'خيار'),
    ('fattoush', 2, 'فلفل رومي'),
    ('fattoush', 2, 'نعناع'),
    ('fattoush', 3, 'ليمون'),
    ('fattoush', 3, 'خل'),
    ('fattoush', 3, 'سماق'),
    ('fattoush', 3, 'ملح'),
    ('fattoush', 3, 'زيت'),
    ('sambousak', 1, 'دقيق'),
    ('sambousak', 1, 'زيت'),
    ('sambousak', 1, 'ملح'),
    ('sambousak', 1, 'مية'),
    ('sambousak', 2, 'بصل'),
    ('sambousak', 2, 'لحم مفروم'),
    ('sambousak', 2, 'بهارات مشكلة'),
    ('sambousak', 2, 'فلفل أسود'),
    ('sambousak', 3, 'بقدونس'),
    ('onion-soup', 1, 'بصل'),
    ('onion-soup', 1, 'زبدة'),
    ('onion-soup', 2, 'ملح'),
    ('onion-soup', 3, 'دقيق'),
    ('onion-soup', 4, 'مية'),
    ('onion-soup', 4, 'ورق لورا'),
    ('onion-soup', 4, 'فلفل أسود'),
    ('onion-soup', 5, 'جبنة موتزاريلا'),
    ('onion-soup', 5, 'توست'),
    ('kaware-soup', 1, 'كوارع'),
    ('kaware-soup', 1, 'مية'),
    ('kaware-soup', 2, 'بصل'),
    ('kaware-soup', 2, 'حبهان'),
    ('kaware-soup', 2, 'ورق لورا'),
    ('kaware-soup', 2, 'فلفل أسود'),
    ('kaware-soup', 3, 'ملح'),
    ('kaware-soup', 4, 'ثوم'),
    ('kaware-soup', 4, 'سمنة'),
    ('kaware-soup', 4, 'خل'),
    ('kaware-soup', 6, 'ليمون')
) as v (dish_id, pos, name)
join cook_step s on s.dish_id = v.dish_id and s.sort_order = v.pos
join ingredient i on i.name = v.name
where v.dish_id in (select id from v24_new_dish)
on conflict do nothing;

-- Every new dish must have all its ingredients (a misspelt name would drop one silently).
do $$
declare
    missing int;
begin
    select count(*) into missing
    from v24_new_dish n
    where (select count(*) from dish_ingredient di where di.dish_id = n.id) = 0
       or (select count(*) from cook_step cs where cs.dish_id = n.id) = 0;
    if missing > 0 then
        raise exception 'V24: % new dishes have no ingredients or steps', missing;
    end if;
end $$;

drop table v24_new_dish;
