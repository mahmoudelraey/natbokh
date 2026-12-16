-- A new kind of meal, APPETIZER (مقبلات): the soups, salads, dips and pickles we already have.
-- They stay in their other meals too.
alter table dish_meal drop constraint dish_meal_meal_check;
alter table dish_meal add constraint dish_meal_meal_check
    check (meal in ('BREAKFAST', 'LUNCH', 'DINNER', 'APPETIZER', 'DESSERT'));

insert into dish_meal (dish_id, meal)
select id, 'APPETIZER' from dish where id in (
    'orzo-soup', 'vegetable-soup', 'seafood-soup', 'chicken-soup', 'tomato-soup',
    'mushroom-soup', 'lentil-soup', 'hummus-el-sham', 'green-salad', 'tahini-salad',
    'yogurt-salad', 'baba-ghanoush', 'potato-salad', 'coleslaw', 'toumeya',
    'mixed-pickles', 'pickled-eggplant', 'bessara', 'fried-cauliflower', 'french-fries',
    'kibbeh'
)
on conflict do nothing;
