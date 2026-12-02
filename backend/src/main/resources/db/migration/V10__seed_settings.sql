-- Default settings. From here on they are changed in the admin (الإعدادات), not in files.
-- ON CONFLICT DO NOTHING: values already saved (e.g. edited in the admin) are kept.
--
-- Secrets are NOT here (this file is in git):
--   * API keys and the Azure key: typed in the admin, stored encrypted with SETTINGS_SECRET.
--   * admin.password: set on the first start from ADMIN_PASSWORD (or a random one printed
--     in the log), stored as a hash. Change it in the admin.

INSERT INTO app_setting (setting_key, value) VALUES
    -- الذكاء الاصطناعي
    ('ai.suggestions-count',          '5'),
    ('ai.max-tokens',                 '1400'),
    ('ai.cache-minutes',              '60'),
    ('ai.cuisine',                    'EGYPTIAN'),
    -- حدود الاستخدام اليومية (saved/cached answers don't count)
    ('quota.device-daily-limit',      '10'),
    ('quota.ip-daily-limit',          '40'),
    ('quota.zone',                    'Africa/Cairo'),
    -- اعتماد أكلات الذكاء الاصطناعي
    ('trust.completions-to-trust',    '1'),
    ('trust.dislikes-to-reject',      '3'),
    ('trust.min-seconds',             '60'),
    ('trust.min-time-fraction',       '0.5'),
    -- الصوت (Azure Speech, Free F0 = 500,000 characters/month)
    ('tts.key',                       NULL),
    ('tts.region',                    ''),
    ('tts.voice',                     'ar-EG-SalmaNeural'),
    ('tts.rate',                      '-8%'),
    ('tts.monthly-char-limit',        '450000'),
    ('tts.timeout-seconds',           '15'),
    -- دخول لوحة التحكم
    ('admin.username',                'admin'),
    ('admin.password',                NULL),
    -- الويب
    ('cors.allowed-origin-patterns',  'http://localhost:*,http://127.0.0.1:*')
ON CONFLICT (setting_key) DO NOTHING;

-- AI services (asked in parallel). Keys are added in the admin; a service without a key stays off.
INSERT INTO ai_provider (id, label, type, enabled, base_url, model, timeout_seconds, daily_limit,
                         max_concurrent, max_tokens, extra_body, sort_order) VALUES
    -- Groq free tier, fast. Key: https://console.groq.com/keys
    ('groq', 'Groq', 'openai', TRUE, 'https://api.groq.com/openai/v1',
     'openai/gpt-oss-120b', 60, 1000, 4, 4000, '{"reasoning_effort":"low"}', 10),
    -- Google Gemini free tier, best Arabic. Key: https://aistudio.google.com/apikey
    ('gemini', 'Gemini', 'openai', TRUE, 'https://generativelanguage.googleapis.com/v1beta/openai',
     'gemini-flash-lite-latest', 60, 500, 4, 3000, NULL, 20),
    -- Cloudflare Workers AI (free daily allowance). Put your Account ID in the URL and an
    -- API token with "Workers AI" permission as the key, then turn it on.
    ('cloudflare', 'Cloudflare', 'openai', FALSE,
     'https://api.cloudflare.com/client/v4/accounts/{ACCOUNT_ID}/ai/v1',
     '@cf/openai/gpt-oss-120b', 60, 0, 4, 4000, '{"reasoning_effort":"low"}', 30),
    -- Cerebras: very fast but paid after a $5 trial credit.
    ('cerebras', 'Cerebras', 'openai', FALSE, 'https://api.cerebras.ai/v1',
     'gpt-oss-120b', 60, 300, 4, 4000, '{"reasoning_effort":"low"}', 40),
    -- Local Ollama: free and unlimited but slow without a GPU (turn on for local development).
    ('ollama', 'Ollama', 'ollama', FALSE, 'http://localhost:11434',
     'qwen3:4b', 300, 0, 1, 2500, NULL, 50)
ON CONFLICT (id) DO NOTHING;
