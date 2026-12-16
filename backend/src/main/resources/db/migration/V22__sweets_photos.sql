-- Photos for the sweets of V21. A dish the admin already gave a photo keeps it.
update dish d
set card_image = coalesce(d.card_image, '/api/v1/images/library/' || v.id || '.jpg'),
    hero_image = coalesce(d.hero_image, '/api/v1/images/library/' || v.id || '.jpg')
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
where (d.id = v.id or d.name = v.name)
  and d.card_image is null
  and d.hero_image is null;
