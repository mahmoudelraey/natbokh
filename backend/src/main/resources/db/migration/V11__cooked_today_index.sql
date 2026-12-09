-- "الأكتر طبخاً النهارده" on the home screen counts today's cooks across all users.
CREATE INDEX cooked_dish_time_idx ON cooked_dish (cooked_at);
