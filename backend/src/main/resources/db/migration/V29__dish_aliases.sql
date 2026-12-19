-- Other names of our dishes ("أسماء تانية"): search finds the dish by them, and an AI dish
-- with one of these names is answered with our recipe. The admin adds them in the dish
-- editor, or with "دي نفس أكلة…" on an AI dish.
create table dish_alias (
    dish_id  varchar(60)  not null references dish (id) on delete cascade,
    alias    varchar(120) not null,
    primary key (dish_id, alias)
);

insert into dish_alias (dish_id, alias)
select d.id, v.alias
from (values
    ('طعمية', 'فلافل'),
    ('كشري', 'كشرى'),
    ('فول مدمس', 'فول'),
    ('ملوخية', 'ملوخية خضرا'),
    ('رز بلبن', 'أرز باللبن'),
    ('مكرونة بشاميل', 'مكرونة بالبشاميل')
) as v (name, alias)
join dish d on d.name = v.name
on conflict do nothing;
