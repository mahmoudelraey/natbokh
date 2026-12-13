-- Login with Google instead of a mobile number (no SMS check was possible for free).
-- Old phone accounts keep their history: a phone still logged in links Google once and
-- moves over (see UserService.loginWithGoogle).

ALTER TABLE app_user ALTER COLUMN phone DROP NOT NULL;
ALTER TABLE app_user ADD COLUMN google_sub VARCHAR(64) UNIQUE;  -- Google's fixed id for the account
ALTER TABLE app_user ADD COLUMN email      VARCHAR(254);
ALTER TABLE app_user ADD COLUMN photo_url  VARCHAR(500);

-- The app's Google "Web client" id(s) the tokens must be made for (Google Cloud → Credentials).
-- Empty = Google login is off. Edited in the admin: الإعدادات → تسجيل الدخول.
INSERT INTO app_setting (setting_key, value) VALUES ('auth.google-client-ids', '')
ON CONFLICT (setting_key) DO NOTHING;
