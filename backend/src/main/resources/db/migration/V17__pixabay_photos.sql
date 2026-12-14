-- AI dish photos come from Pixabay instead of Pexels (Pexels stopped giving out API keys).
-- A Pexels key saved earlier doesn't work on Pixabay, so it is dropped.
DELETE FROM app_setting WHERE setting_key = 'photos.pexels-key';

-- Free key from https://pixabay.com/api/docs/ (empty = no photos are searched).
INSERT INTO app_setting (setting_key, value) VALUES ('photos.pixabay-key', NULL)
ON CONFLICT (setting_key) DO NOTHING;
