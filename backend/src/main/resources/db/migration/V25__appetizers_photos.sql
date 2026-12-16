-- Photos for the appetizers of V24. A dish the admin already gave a photo keeps it.
update dish d
set card_image = '/api/v1/images/library/' || v.id || '.jpg',
    hero_image = '/api/v1/images/library/' || v.id || '.jpg'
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
where (d.id = v.id or d.name = v.name)
  and d.card_image is null
  and d.hero_image is null;
