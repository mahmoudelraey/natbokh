-- Local testing only (NOT a migration): fills "الأكتر طبخاً النهارده" with fake cooks for today.
-- Run:   Get-Content backend\dev\seed-trending.sql | docker exec -i natbokh-db psql -U natbokh -d natbokh
-- Undo:  docker exec natbokh-db psql -U natbokh -d natbokh -c "DELETE FROM app_user WHERE phone LIKE '+2010000000%'"

-- Five fake users (phones +201000000001 … +201000000005).
INSERT INTO app_user (phone, name)
SELECT '+20100000000' || n, 'تجربة ' || n FROM generate_series(1, 5) n
ON CONFLICT (phone) DO NOTHING;

-- How many of them cooked each catalog dish today: kabsa 5, shakshuka 4, ful 3, lentil-soup 2, pasta-tomato 1.
-- dish_json is only read for AI dishes, so '{}' is fine for catalog dishes.
INSERT INTO cooked_dish (user_id, dish_id, dish_name, dish_json, cooked_at)
SELECT u.id, d.dish_id, d.dish_name, '{}', now() - (random() * interval '2 hours')
  FROM (VALUES ('kabsa', 'كبسة', 5),
               ('shakshuka', 'شكشوكة', 4),
               ('ful', 'فول', 3),
               ('lentil-soup', 'شوربة عدس', 2),
               ('pasta-tomato', 'مكرونة بالصلصة', 1)) AS d(dish_id, dish_name, cooks)
  JOIN app_user u ON u.phone LIKE '+2010000000%'
   AND right(u.phone, 1)::int <= d.cooks;
