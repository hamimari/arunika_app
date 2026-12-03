## Context
A single VPS hosts everything: Postgres, Redis, the Go API and the backoffice, all in Docker Compose, plus the static landing site. The app and all three web surfaces must be on HTTPS before Play review. The work spans the backend, landing and app repos, plus server and Play Console setup that lives outside any repo.

## Goals / Non-Goals
- Goals: a secure, repeatable deploy on one VPS; no development URLs in production; a checklist that gets the app from internal testing to a production release.
- Non-Goals: high availability, auto-scaling, CI-driven deploys, zero-downtime migrations.

## Decisions

### A compose overlay rather than editing the base file
`docker-compose.yml` stays as it is for local development, and `docker-compose.test.yml` already overlays it for e2e. `docker-compose.prod.yml` follows the same pattern, using `!reset` to drop the Postgres and Redis ports and `!override` to rebind the app and backoffice to loopback. That syntax needs Compose ≥ 2.24.
- Why no host ports for data services: Docker inserts its own iptables rules ahead of `ufw`, so the firewall cannot be relied on to hide a published port. Admin access goes through `docker compose exec postgres psql …` or an SSH tunnel.
- The backoffice API URL is pinned in the overlay rather than read from `.env`. It is baked into both the JS bundle and the backoffice's CSP, so a missing `.env` value must not silently ship a bundle that calls `localhost`.

### Caddy on the host for TLS
Caddy obtains and renews Let's Encrypt certificates with no extra tooling, and its config fits in one short file.
- Nginx + certbot was considered and rejected: more moving parts for the same result.
- A Caddy container was also considered. It would need the landing files mounted and a network shared with compose. Running Caddy on the host with `127.0.0.1` upstreams is simpler.
- Headers: HSTS on all three sites. The API's own headers come from `SecurityHeadersMiddleware` and the backoffice's from its nginx snippet, so Caddy adds a CSP only for the landing site. That CSP allows `img-src https:`, because pack images are admin-entered URLs, and `style-src 'unsafe-inline'`, because the legal pages use inline style attributes.
- Client IPs: Caddy replaces any incoming `X-Forwarded-For` with the real peer address (it trusts no proxies by default). Gin's `ClientIP()`, used for rate limiting and consent records, therefore sees the real client and not the Docker gateway.

### CORS via env var, defaulting to open
Browsers enforce CORS; the mobile app sends no `Origin`. Auth uses bearer tokens, not cookies, so open CORS was never a credential leak, but in production it lets any website script the API from a visitor's browser. `CORS_ALLOWED_ORIGINS` narrows it. Leaving it unset keeps local development and the e2e stack working without configuration.

### App defaults to production
A forgotten `--dart-define` at release time is the costlier mistake, because it would ship an app pointing at ngrok. Developers already pass the define for the emulator (`10.0.2.2`), and the integration and perf scripts pass it too.

### Landing chooses its API by hostname
The landing site is plain static files with no build step. Picking `localhost:8080` when the page is served from localhost keeps local development and `prerelease_check.sh` working without a build step or a second copy of the file.

### Media on a custom domain
`r2.dev` is blocked by Internet Positif. An R2 custom domain requires the zone on Cloudflare DNS. Existing rows then need their URLs rewritten, with one SQL `REPLACE` per media column, run after a backup.

## Risks / Trade-offs
- **Single VPS is a single point of failure.** Mitigated by nightly off-server `pg_dump` backups and an uptime monitor; accepted for launch scale.
- **Developers who run the app without the define now hit production.** This is documented in the README. Test accounts created that way land in production data.
- **Closed-test timing:** the 14-day, 12-tester requirement (personal accounts only) is the longest step, so start it first and run the server work in parallel.

## Rollout
1. VPS, DNS, Caddy, stack up, health check.
2. Landing deployed; legal URLs live.
3. Release build with the production defines, uploaded to internal testing; real-device checks.
4. Closed test (if required), then apply for production and do a staged rollout.
5. Post-deploy scans (ZAP, curl headers, k6, Lighthouse) and content fixes.

Rollback: the app keeps its previous release on Play. On the server, `git checkout <previous>` and re-run the overlay `up`. Database restores come from the latest `pg_dump`.
