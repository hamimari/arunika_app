Tick each box when it's done. Sections 3, 4 and 9 can run in parallel with the others; start 9.1 (closed test) early if it applies, since it takes 14 days.

## 1. Code changes (repos)
- [x] 1.1 Backend: `docker-compose.prod.yml`. No host ports for Postgres and Redis; app and backoffice on `127.0.0.1`; backoffice built with `VITE_API_BASE_URL=https://api.haloarunika.com`; container log rotation
- [x] 1.2 Backend: `deploy/Caddyfile` for the three sites, with HSTS, the `www` redirect and the landing security headers (checked with `caddy validate`)
- [x] 1.3 Backend: `CORS_ALLOWED_ORIGINS` in `routes/router.go`, with `TestAllowedOrigins` and `TestRoutes_CORSRestrictsOrigins`
- [x] 1.4 Backend: `.env.example` and README (production values, `CORS_ALLOWED_ORIGINS`, `MIDTRANS_BASE_URL`/`MIDTRANS_CORE_API_URL`, the single-VPS deploy steps)
- [x] 1.5 Landing: `script.js` calls `https://api.haloarunika.com` (localhost when served locally)
- [x] 1.6 App: `AppConfig.apiBaseUrl` defaults to `https://api.haloarunika.com`; README updated
- [ ] 1.7 Commit and push arunika-backend, arunika-landing and arunika_app

## 2. DNS and VPS
- [ ] 2.1 DNS A records for `haloarunika.com`, `www`, `api` and `admin` → VPS IP; confirm with `dig +short`
- [ ] 2.2 Non-root sudo user; SSH key login only (`PasswordAuthentication no`, `PermitRootLogin no`)
- [ ] 2.3 `ufw`: allow 22, 80 and 443 only; enable it
- [ ] 2.4 Automatic security updates (`unattended-upgrades`)
- [ ] 2.5 Install Docker Engine and the Compose plugin (≥ 2.24, for `!reset`/`!override`)
- [ ] 2.6 Install Caddy from its official apt repository

## 3. Backend and backoffice on the VPS
- [ ] 3.1 Clone arunika-backend, arunika-backoffice and arunika-landing side by side under `/opt/arunika`
- [ ] 3.2 Create `.env` from `.env.example` with new secrets (`openssl rand -base64 48` for `JWT_SECRET`; strong `DB_PASSWORD` and `REDIS_PASSWORD`) and `chmod 600 .env`
- [ ] 3.3 Set `APP_DOMAIN=https://haloarunika.com` and `CORS_ALLOWED_ORIGINS=https://admin.haloarunika.com,https://haloarunika.com`
- [ ] 3.4 SMTP: a real provider with a sender on `haloarunika.com`; add SPF, DKIM and DMARC DNS records
- [ ] 3.5 `FIREBASE_SERVICE_ACCOUNT_JSON` (raw JSON on one line)
- [ ] 3.6 Midtrans production: `MIDTRANS_SERVER_KEY`, `MIDTRANS_CLIENT_KEY`, `MIDTRANS_BASE_URL=https://app.midtrans.com`, `MIDTRANS_CORE_API_URL=https://api.midtrans.com` (only needed if `alternative_billing` will be on)
- [ ] 3.7 Change the admin email and password in `db/seeds/R__seed_admin_user.sql` on the server before the first start
- [ ] 3.8 `docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d --build`; all services healthy in `ps`
- [ ] 3.9 From another machine: ports 5432, 6380, 8080 and 3000 are closed (`nc -vz <ip> <port>`)

## 4. TLS and landing site
- [ ] 4.1 `sudo mkdir -p /srv/haloarunika /var/log/caddy`; rsync arunika-landing into `/srv/haloarunika` (excluding `.git`, `scripts` and `prerelease-reports`)
- [ ] 4.2 Copy `deploy/Caddyfile` to `/etc/caddy/Caddyfile`; `sudo systemctl reload caddy`
- [ ] 4.3 `https://api.haloarunika.com/health` returns OK
- [ ] 4.4 Log in at `https://admin.haloarunika.com` with the new admin account
- [ ] 4.5 `https://haloarunika.com` shows the live product list; `privacy-policy.html`, `terms.html` and `account-deletion.html` load
- [ ] 4.6 `https://www.haloarunika.com` redirects to the apex domain

## 5. Media domain (r2.dev is blocked in Indonesia)
- [ ] 5.1 Move `haloarunika.com` DNS to Cloudflare (or add the zone) so R2 can use a custom domain
- [ ] 5.2 Add `media.haloarunika.com` as the R2 bucket's custom domain
- [ ] 5.3 Back up, then rewrite stored media URLs from `pub-….r2.dev` to `media.haloarunika.com` (one `UPDATE … REPLACE(...)` per media column)
- [ ] 5.4 No `r2.dev` URLs remain in content tables; images load on an Indonesian mobile network

## 6. Operations
- [ ] 6.1 Nightly `pg_dump` cron job, copied off the VPS (for example to R2), keeping 14 days
- [ ] 6.2 Restore the latest dump into a scratch Postgres once to prove it works
- [ ] 6.3 Uptime monitor on `https://api.haloarunika.com/health` and `https://haloarunika.com`, alerting by email

## 7. Content
- [ ] 7.1 Upload `kancil-1-16x9.jpeg` and replace the kancil page's Image URL
- [ ] 7.2 In arunika-backoffice: `API_BASE_URL=https://api.haloarunika.com node scripts/audit_page_images.ts` (with the admin credentials)
- [ ] 7.3 Re-crop and replace every page the audit lists; re-run until it's clean
- [ ] 7.4 Premium packs, products and prices in the backoffice match the Play Console products

## 8. Release build and device checks
- [ ] 8.1 Bump `versionCode` above the last uploaded bundle
- [ ] 8.2 `flutter build appbundle --release --dart-define=API_BASE_URL=https://api.haloarunika.com --dart-define=MIDTRANS_CLIENT_KEY=<production> --dart-define=MIDTRANS_SNAP_JS_URL=https://app.midtrans.com/snap/snap.js`
- [ ] 8.3 Back up the release keystore and `key.properties` somewhere safe outside the repo
- [ ] 8.4 Upload to internal testing and install on a real phone
- [ ] 8.5 Real-device checks: sign-up with the email OTP, AR scan, the dongeng page curl, Play purchase and cancelling the purchase sheet, push notification, account deletion request

## 9. Google Play Console
- [ ] 9.1 Personal developer account only: create a closed testing track, add 12+ testers (Google Group), share the opt-in link, and keep them opted in for 14 consecutive days
- [ ] 9.2 Google Cloud Pub/Sub topic; grant `google-play-developer-notifications@system.gserviceaccount.com` the Publisher role
- [ ] 9.3 Push subscription to `https://api.haloarunika.com/payment/play/rtdn`
- [ ] 9.4 Play Console → Monetization setup: set the topic; "Send test notification" reaches the backend
- [ ] 9.5 Service account for `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` invited in Users & permissions (financial data + manage orders); set it in `.env` with `ANDROID_PACKAGE_NAME=com.arunika` and restart `app`
- [ ] 9.6 Subscription and in-app products are Active, with prices set
- [ ] 9.7 Midtrans dashboard notification URL → `https://api.haloarunika.com/payment/webhook` (if Midtrans is used)
- [ ] 9.8 App content: privacy policy URL `https://haloarunika.com/privacy-policy.html`
- [ ] 9.9 App content: Data safety form, from `docs/play-store-data-safety.md`
- [ ] 9.10 App content: content rating questionnaire, from `docs/play-store-content-rating.md`
- [ ] 9.11 App content: target audience and Families policy declarations; ads declaration; account deletion URL `https://haloarunika.com/account-deletion.html`
- [ ] 9.12 Store listing: app name, short and full description (Indonesian), icon 512×512, feature graphic 1024×500, at least 2 phone screenshots
- [ ] 9.13 After the closed test: apply for production access and answer the questionnaire
- [ ] 9.14 Create the production release: countries = Indonesia, staged rollout (10% → 50% → 100%), watching crashes and ANRs in Android vitals and Crashlytics between steps
- [ ] 9.15 Once the app is public, link the landing page's Play Store badge to `https://play.google.com/store/apps/details?id=com.arunika` and redeploy the landing site

## 10. Post-deploy checks (`docs/prerelease-triage.md` → "Re-run once a deployment URL exists")
- [ ] 10.1 ZAP baseline against `https://admin.haloarunika.com` and `https://haloarunika.com`
- [ ] 10.2 `curl -I` on the API, backoffice and landing: HSTS and the security headers are present
- [ ] 10.3 k6: `TARGET_URL=https://api.haloarunika.com k6 run scripts/load-test.js` (outside peak hours)
- [ ] 10.4 Lighthouse against `https://haloarunika.com`; record the score
- [ ] 10.5 Update `docs/prerelease-triage.md` with the results, and mark the landing "Verify on host" item resolved
