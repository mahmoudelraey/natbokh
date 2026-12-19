-- مسقعة is a dinner dish (عشا), not lunch.
insert into dish_meal (dish_id, meal)
select id, 'DINNER' from dish where id = 'moussaka'
on conflict do nothing;

delete from dish_meal where dish_id = 'moussaka' and meal = 'LUNCH';

-- AI dishes saved as lunch with that name (مسقعة باللحمة، مسقعة بالفراخ…).
update ai_dish
set meals = 'DINNER',
    payload = jsonb_set(payload, '{meals}', '["DINNER"]'::jsonb),
    updated_at = now()
where translate(name, 'ةه', 'هه') like 'مسقعه%'
  and position('LUNCH' in meals) > 0;
