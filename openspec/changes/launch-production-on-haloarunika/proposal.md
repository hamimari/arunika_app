## Why
The app is on Google Play internal testing, pointed at a developer ngrok URL, and nothing runs in production yet. The owner now has a VPS and the domain `haloarunika.com`. Several things block a public release:

- **No production hosting.** The backend, backoffice and landing site only run locally or on the e2e stack.
- **Unsafe server defaults.** `docker-compose.yml` publishes Postgres (5432) and Redis (6380) on every interface. Docker's own iptables rules bypass `ufw`, so on a VPS the database would be reachable from the internet. The default `DB_PASSWORD` is `changeme`, and the admin seed ships a known login.
- **Hardcoded development URLs.** The app falls back to the ngrok URL when `API_BASE_URL` is not passed. The landing page calls `http://localhost:8080`, so its product section would be empty in production.
- **Open CORS.** The API allows any browser origin (`AllowOrigins: "*"`).
- **Media blocked in Indonesia.** Images and audio are served from `r2.dev`, which Internet Positif (Telkom) blocks.
- **Play Console prerequisites.** Before production access: Play Billing real-time notifications (RTDN), the App content forms, a store listing, and, for a personal developer account, a closed test with at least 12 testers for 14 days in a row.

## What Changes
- **Domains:** `haloarunika.com` (landing), `admin.haloarunika.com` (backoffice), `api.haloarunika.com` (backend) and, pending Cloudflare DNS, `media.haloarunika.com` (R2 media).
- **Backend production compose overlay** (`docker-compose.prod.yml`): Postgres and Redis get no host ports. The API and backoffice bind to `127.0.0.1` only. The backoffice is built against `https://api.haloarunika.com`. Container logs are capped.
- **Caddy reverse proxy** (`deploy/Caddyfile`): automatic TLS for the three sites, HSTS, `www` → apex redirect, and the security headers the ZAP scan flagged as missing on the landing site.
- **Configurable CORS:** a new `CORS_ALLOWED_ORIGINS` env var (comma-separated). When unset, any origin is allowed, as before, for local and e2e use. In production it lists the backoffice and landing origins.
- **Landing API URL:** `script.js` calls `https://api.haloarunika.com`, or `http://localhost:8080` when the site is served from localhost.
- **App default API URL:** `AppConfig.apiBaseUrl` defaults to `https://api.haloarunika.com` instead of ngrok, so a release build without the define still targets production. Local development must now pass `--dart-define=API_BASE_URL=…`.
- **Docs:** `.env.example` and the backend README document the production values and the single-VPS deployment. The app README uses the real API URL in the release build command.
- **Operations and Play Console steps**, tracked in `tasks.md`: VPS hardening, secrets, backups, uptime monitoring, the media domain, RTDN, App content, the closed test, staged production rollout, and the post-deploy re-scans from `docs/prerelease-triage.md`.

## Impact
- Affected specs: `production-deployment` (ADDED, new capability), `play-store-release-readiness` (ADDED)
- Affected code (already implemented, not yet committed):
  - `arunika-backend`: `docker-compose.prod.yml` (new), `deploy/Caddyfile` (new), `routes/router.go` + `routes/router_test.go` (CORS), `.env.example`, `README.md`
  - `arunika-landing`: `script.js`
  - `arunika_app`: `lib/config/app_config.dart`, `README.md`
  - `arunika-backoffice`: no change; its API origin comes from the compose build arg.
- Out of scope: Kubernetes or multi-server setups, CI/CD auto-deploy, a managed database, and the versioned legal documents (`serve-versioned-legal-documents`, which is not required for launch).
