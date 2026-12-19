-- غدا and عشا are main dishes: soups, salads, pickles and fries are under مقبلات only.
-- (V23 had left them in their other meals too.) Breakfast keeps its sides: بطاطس محمرة,
-- بابا غنوج and بصارة are breakfast as well.
delete from dish_meal
where meal in ('LUNCH', 'DINNER')
  and dish_id in (select dish_id from dish_meal where meal = 'APPETIZER');

-- AI dishes saved from a full lunch or dinner menu (its soup, its salad) were saved under that
-- meal: move them to مقبلات, the same names the app now treats as sides.
update ai_dish
set meals = case when position('BREAKFAST' in meals) > 0 then 'APPETIZER,BREAKFAST' else 'APPETIZER' end,
    payload = jsonb_set(payload, '{meals}',
        case when position('BREAKFAST' in meals) > 0 then '["BREAKFAST","APPETIZER"]'::jsonb
             else '["APPETIZER"]'::jsonb end),
    updated_at = now()
where (meals = '' or position('LUNCH' in meals) > 0 or position('DINNER' in meals) > 0)
  and translate(regexp_replace(name, '^ال', ''), 'أإآةى', 'اااهي') ~ (
      '^(شوربه|عدس اصفر|سلطه|طحينه|بابا غنوج|توميه|كول سلو|زبادي|مخلل|طرشي|تبوله|فتوش'
      || '|لمون معصفر|ليمون معصفر|زيتون|حمص ب|بطاطس|باذنجان|قرنبيط|سمبوسك)')
  and translate(name, 'أإآةى', 'اااهي') !~ '(فواكه|بالبيض|بالصلصه|لحمه|لحم|فراخ|كفته|مفروم|بشاميل| ورز| بالرز)';
