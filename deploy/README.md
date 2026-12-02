# Deploy to DigitalOcean (same flow as FieldOps)

The code lives in a private GitHub repo, cloned on the server in `/opt/natbokh/app`.
Updating = push from your PC, then run `deploy/deploy.sh` on the server
(`git pull` → build → start DB → wait for the API (Flyway) → start the rest → clean old images).

```
phone apps ─┐
            ├──>  http://<server-ip>:8081  ── Caddy ──┬── /api/*  ──> Spring Boot (api) ──> Postgres (db)
admin (web)─┘                                         └── /*      ──> Angular admin files
```

The Droplet is shared with FieldOps: natbokh uses port **8081** (FieldOps' Caddy keeps 80/443),
its own containers (`natbokh-…`), its own database and volumes. Ollama is off on the server.

## 1. Put natbokh on GitHub (once, on your PC)

Create an **empty private** repo on GitHub, e.g. `natbokh` (no README, no .gitignore). Then:

```powershell
cd C:\personal\projects\natbokh
git init -b main
git add .
git update-index --chmod=+x deploy/deploy.sh deploy/backup.sh deploy/setup-server.sh
git status            # check: no .env, no backend/config, no node_modules/target/build
git commit -m "natbokh: mobile, backend, admin, deploy"
git remote add origin https://github.com/<your-user>/natbokh.git
git push -u origin main
```

Secrets are **not** in git: local AI keys are in `backend/config/application.properties`
(ignored), server secrets in `/opt/natbokh/app/deploy/.env` (ignored).

## 2. Let the server read the repo (once, on the server)

A read-only **deploy key** for this repo:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/natbokh_deploy -N "" -C "natbokh-server"
cat >> ~/.ssh/config <<'CFG'
Host github-natbokh
  HostName github.com
  User git
  IdentityFile ~/.ssh/natbokh_deploy
  IdentitiesOnly yes
CFG
cat ~/.ssh/natbokh_deploy.pub
```

GitHub → the `natbokh` repo → **Settings → Deploy keys → Add deploy key** → paste → leave
"Allow write access" **off** → Add.

```bash
sudo mkdir -p /opt/natbokh && sudo chown -R deploy:deploy /opt/natbokh
git clone git@github-natbokh:<your-user>/natbokh.git /opt/natbokh/app
```

(If FieldOps pulls over HTTPS with a saved token instead, you can do the same here:
`git clone https://github.com/<your-user>/natbokh.git /opt/natbokh/app`.)

## 3. Secrets (once, on the server)

```bash
cd /opt/natbokh/app/deploy
cp .env.example .env
nano .env
```

| Variable | Value |
|---|---|
| `POSTGRES_PASSWORD` | long random string |
| `SETTINGS_SECRET` | long random string (`openssl rand -base64 32`). Encrypts the API keys in the database. **Set once, never change.** |
| `ADMIN_PASSWORD` | first start only (stored as a hash; empty = random one in the log) |
| `HTTP_PORT` / `HTTPS_PORT` | `8081` / `8443` (FieldOps uses 80/443) |
| `SITE_ADDRESS` | `:80` (port inside the container — keep it) |

Everything else (AI services and their keys, daily limits, voice, admin login, CORS) lives in the
database: defaults come from Flyway (`V10__seed_settings.sql`), changes are made in the admin's
**الإعدادات** page and apply without a restart. Old keys left in `.env` (`GROQ_API_KEY`,
`AZURE_SPEECH_KEY`…) are copied into the database once, then can be deleted.

## 4. Deploy

```bash
/opt/natbokh/app/deploy/deploy.sh
```

First run: ~5 minutes. Then check:

- Admin: `http://<IP>:8081/`
- API: `http://<IP>:8081/api/v1/dishes`
- AI: `http://<IP>:8081/api/v1/ai/status` → `{"available": true}`
  (details, admin only: `curl -u admin:<ADMIN_PASSWORD> http://localhost:8081/api/v1/admin/ai/status`)
- FieldOps still works: `docker ps` shows the `fieldops-…` and `natbokh-…` containers all **Up**.

If you use a DigitalOcean Cloud Firewall, allow inbound **TCP 8081**.

## Every update

```powershell
# PC
git add . ; git commit -m "..." ; git push
```
```bash
# server
/opt/natbokh/app/deploy/deploy.sh
```

## Backups

```bash
/opt/natbokh/app/deploy/backup.sh          # now
crontab -e                                  # daily at 03:30:
30 3 * * * /opt/natbokh/app/deploy/backup.sh >> /opt/natbokh/backups/backup.log 2>&1
```

Restore: `gunzip -c /opt/natbokh/backups/<file>.sql.gz | docker compose -f /opt/natbokh/app/deploy/docker-compose.yml exec -T db psql -U natbokh natbokh`

## Point the app at the server

```powershell
flutter run -d chrome --dart-define=API_URL=http://<IP>:8081
```

## Later: a domain with HTTPS

FieldOps' Caddy already owns 80/443, so add natbokh there instead of a second Caddy: in
`/opt/fieldops/app/deploy/Caddyfile` add a site block `natbokh.com { reverse_proxy <host>:8081 }`
(I can prepare the exact config when you have the domain), reload FieldOps' Caddy, and build the
app with `--dart-define=API_URL=https://natbokh.com`. Store releases need HTTPS.

## Everyday commands (server)

```bash
cd /opt/natbokh/app/deploy
docker compose ps
docker compose logs -f api
docker compose restart api
```
Avoid `docker system prune -a` / `docker volume prune` on this shared server (they can remove FieldOps data).

---

Alternative without GitHub: `deploy/deploy.ps1` uploads the code from your PC over SSH
(`-Server <IP> -User deploy -Port 8081 -KeyFile <private key>`), into `/opt/natbokh`.
