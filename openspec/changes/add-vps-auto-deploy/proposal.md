## Why
`launch-production-on-haloarunika` puts the backend and backoffice on one VPS, but every update is manual: SSH in, `git pull`, re-run `docker compose up`. That change listed CI/CD auto-deploy as out of scope. Manual deploys are easy to forget, easy to run from the wrong commit, and nothing checks the result afterwards. The merge workflows already prove each commit against the full stack (Go E2E in the backend, Playwright in the backoffice), so the commits that pass can go straight to production.

## What Changes
- **Deploy on merge to `master`:** a new `deploy.yml` workflow in arunika-backend and in arunika-backoffice. It runs only after that repo's existing `Merge` workflow passes for a push to `master`. It deploys the exact commit the E2E suite tested.
- **Build on the VPS over SSH:** CI does not build images. It opens an SSH connection and the VPS runs the existing compose files (`docker-compose.yml` + `docker-compose.prod.yml`) with `--build`. No registry is involved.
- **One deploy script:** `deploy/deploy.sh` in arunika-backend checks out the requested commit and rebuilds only the affected service:
  - a backend deploy runs Flyway migrations and recreates `app`;
  - a backoffice deploy recreates `backoffice` only;
  - Postgres and Redis are never recreated.
  The script waits for the health checks, records each deploy in a history file, and prunes old images.
- **Restricted deploy key:** the CI key can only run the deploy script.
  - It is a forced command in `authorized_keys`, for a dedicated `deploy` user.
  - The script accepts only `backend|backoffice <40-char sha>`.
  - The workflow pins the VPS host key.
  - The SSH secrets live in a GitHub `production` environment.
- **One deploy at a time across both repos:** a `flock` on the VPS. Each repo also uses a GitHub `concurrency` group.
- **Checks after deploy:**
  - backend: the existing `tests/smoke` suite against `https://api.haloarunika.com`;
  - backoffice: `https://admin.haloarunika.com` returns 200 with HSTS.
  A failure fails the run, and GitHub emails the person who triggered it.
- **Manual deploy and rollback:** `workflow_dispatch` with a `ref` input deploys any commit on `master`, including an earlier one.

## Impact
- Affected specs: `continuous-deployment` (ADDED, new capability)
- Affected code:
  - `arunika-backend`: `.github/workflows/deploy.yml` (new), `deploy/deploy.sh` (new), `README.md` (deploy section)
  - `arunika-backoffice`: `.github/workflows/deploy.yml` (new), `README.md`
- Depends on `launch-production-on-haloarunika`:
  - task 1.7: `docker-compose.prod.yml` and `deploy/Caddyfile` committed to the backend;
  - sections 2–3: VPS hardened, repos cloned under `/opt/arunika`, `.env` in place, first stack started by hand.
- Out of scope: the landing site, the Flutter app, staging environments, a container registry, zero-downtime or blue-green deploys, and automatic rollback.
