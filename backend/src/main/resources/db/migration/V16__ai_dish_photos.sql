-- Photos for AI dishes, found on Pexels by the dish's English name (payload.nameEn).
-- PENDING: not searched yet; FOUND: has a photo (from Pexels or the admin); NOT_FOUND: Pexels had none.
ALTER TABLE ai_dish ADD COLUMN photo_status VARCHAR(12) NOT NULL DEFAULT 'PENDING'
    CHECK (photo_status IN ('PENDING', 'FOUND', 'NOT_FOUND'));

-- Dishes the admin already gave a photo keep it.
UPDATE ai_dish SET photo_status = 'FOUND'
 WHERE payload->>'cardImage' IS NOT NULL OR payload->>'heroImage' IS NOT NULL;

CREATE INDEX ai_dish_photo_pending_idx ON ai_dish (created_at) WHERE photo_status = 'PENDING';

-- Free key from https://www.pexels.com/api/ (empty = no photos are searched).
INSERT INTO app_setting (setting_key, value) VALUES ('photos.pexels-key', NULL)
ON CONFLICT (setting_key) DO NOTHING;
