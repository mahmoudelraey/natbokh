-- Photos for the ingredients Home offers for sweets and appetizers (resources/ingredient-photos).
-- An ingredient the admin already gave a photo keeps it.
update ingredient i
set image = '/api/v1/images/library/ingredient-' || v.file || '.jpg'
from (values
    ('فانيليا', 'vanilla'),
    ('موز', 'banana'),
    ('عسل', 'honey'),
    ('مكسرات', 'nuts'),
    ('شوكولاتة', 'chocolate'),
    ('فراولة', 'strawberry'),
    ('قشطة', 'cream'),
    ('جوز هند', 'coconut'),
    ('كاكاو', 'cocoa'),
    ('برتقال', 'orange'),
    ('تفاح', 'apple'),
    ('زبيب', 'raisins'),
    ('خيار', 'cucumber'),
    ('طماطم', 'tomato'),
    ('حمص', 'chickpeas'),
    ('طحينة', 'tahini'),
    ('زبادي', 'yogurt'),
    ('باذنجان', 'eggplant'),
    ('ليمون', 'lemon'),
    ('بنجر', 'beetroot'),
    ('زيتون أخضر', 'green-olives'),
    ('عدس', 'lentils'),
    ('بقدونس', 'parsley'),
    ('بطاطس', 'potato')
) as v (name, file)
where i.name = v.name
  and (i.image is null or i.image = '');
