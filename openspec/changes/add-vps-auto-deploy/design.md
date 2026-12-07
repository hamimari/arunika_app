## Context
The VPS layout comes from `launch-production-on-haloarunika`:
- `/opt/arunika/arunika-backend` and `/opt/arunika/arunika-backoffice` are cloned side by side;
- the backend's compose files build the backoffice from `../arunika-backoffice`;
- Caddy on the host terminates TLS;
- `.env` exists only on the VPS.

Each repo already has a `Merge` workflow on push to `master`: `Merge (cross-system E2E)` in the backend and `Merge (admin E2E)` in the backoffice. The backend also has `tests/smoke`, which skips unless `SMOKE_BASE_URL` is set.

## Goals / Non-Goals
- Goals: every commit merged to `master` that passes E2E reaches production without anyone touching the server; the deployed commit is exactly the tested one; a failed deploy is visible; a known-good commit can be redeployed in one click.
- Non-Goals: a registry, staging, zero downtime, automatic rollback, deploying the landing site or the app.

## Decisions

### Trigger: `workflow_run` after the repo's own Merge workflow
`deploy.yml` listens for `workflow_run: workflows: [<Merge workflow name>], types: [completed]` and runs only when all of these hold:
- `conclusion == 'success'`
- `event == 'push'`
- `head_branch == 'master'`

These filters matter for two reasons:
- The backend's Merge workflow also runs on `repository_dispatch` when the app or backoffice merges. Those runs test backend `master` that was already deployed, so they must not redeploy.
- The backoffice's Merge workflow also runs for `master-new` and `main`.

The commit deployed is `github.event.workflow_run.head_sha`, not the current tip of `master`. If two merges land close together, each one deploys only after its own E2E passes, in order, because of the concurrency group.
- Rejected alternative: `push` to `master` with deploy as a job in the Merge workflow. That mixes test and deploy permissions in one file, and the Merge workflow also runs for branches and dispatches that must not deploy.

### Build on the VPS
`docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d --build <service>` already works and uses the prod overlay unchanged. Compose builds the new image before stopping the old container, so the API is down only while the container restarts. Flyway runs first because `app` depends on it completing.
- Cost: the Go and Vite builds run on the VPS (about 2 GB of RAM at peak). Build cache and dangling images are pruned after each deploy so the disk doesn't fill up.
- Rejected alternative: build in CI and push to GHCR (chosen against by the owner). It would need `image:` tags in compose and a registry login on the VPS.

### Service-scoped deploys
| Deploy | Checkout | Compose command |
|---|---|---|
| backend | `arunika-backend` → sha | `up -d --build app` (also runs `flyway`; `postgres`/`redis` are unchanged, so they are not recreated) |
| backoffice | `arunika-backoffice` → sha | `up -d --build --no-deps backoffice` |

A backend deploy does not rebuild the backoffice, and a backoffice deploy does not touch the API. The backoffice's API URL is pinned in the prod overlay, so it doesn't depend on the backend's commit.

### `deploy/deploy.sh` and the forced command
- **The key can only deploy.** The CI key is installed for a dedicated `deploy` user as `command="/opt/arunika/arunika-backend/deploy/deploy.sh",no-pty,no-port-forwarding,no-agent-forwarding,no-X11-forwarding ssh-ed25519 …`. The script reads `SSH_ORIGINAL_COMMAND` and accepts only `^(backend|backoffice) [0-9a-f]{40}$`. A leaked key can redeploy a commit that already exists on `master`, and nothing else. The `deploy` user is in the `docker` group, which is root-equivalent, so the forced command is what limits the key.
- **Only commits from `master`.** The script runs `git fetch origin master`, then checks that the sha is an ancestor of `origin/master` (`git merge-base --is-ancestor`), then runs `git checkout --detach <sha>`.
- **Read-only repo access.** The VPS fetches over SSH with a read-only GitHub deploy key per repo. No token is stored on the VPS.
- **Safe to update itself.** A backend deploy checks out a new `deploy.sh` while that script is still running. The body is wrapped in `main() { … }; main "$@"; exit`, so bash parses the whole file before running any of it.
- **One deploy at a time.** The script runs under `flock -w 900 /opt/arunika/.deploy.lock`. GitHub `concurrency` only applies within one repo, so the lock is what stops a backend deploy and a backoffice deploy from overlapping.
- **Deploy history.** Each deploy appends `<UTC time> <service> <old sha> → <new sha> <ok|failed>` to `/opt/arunika/deploy-history.log`.
- **Pruning.** At the end, the script runs `docker image prune -f` and `docker builder prune -f --filter until=168h`.

### Workflow mechanics
- The job uses `environment: production`. That environment holds `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_SSH_KEY` and `DEPLOY_KNOWN_HOSTS` (the backend's also holds the optional smoke canary credentials). The owner can add required reviewers to it later without changing code.
- It uses plain `ssh`, with the key written to a `0600` file and `UserKnownHostsFile` set to the pinned host key. No third-party SSH action, so there is one less supply-chain dependency. Host-key checking stays on.
- `concurrency: { group: deploy-production, cancel-in-progress: false }`, so queued deploys run in order and are never cancelled.
- `permissions: contents: read`.
- `workflow_dispatch` takes an input `ref` (default `master`). The workflow resolves it to a sha with `git rev-parse` after checkout. The VPS ancestry check still applies.

### Verification
- The script polls `docker inspect` for up to 3 minutes until `app` reports healthy (its `/health` check) or the backoffice, which has no health check, is running, and fails otherwise. This avoids `--wait`, which has treated the exited one-shot `flyway` container as a failure in some Compose versions.
- **Backend:** check out the deployed sha and run `go test -tags smoke ./tests/smoke/ -count=1` with `SMOKE_BASE_URL=https://api.haloarunika.com`. This covers health, anonymous content, and auth rejection. Canary login runs only if those secrets are set.
- **Backoffice:** `curl -fsSI https://admin.haloarunika.com` must return 200 with a `strict-transport-security` header.
- A failure marks the run red. GitHub's default failure email is the alert. No chat integration for now.

### Rollback
Run `deploy.yml` from the Actions tab with `ref` set to the last good sha, which is listed in `deploy-history.log` and the run history.
- Migrations are forward-only. Rolling back the code does not undo a migration. Migrations must therefore stay backward-compatible with the previous release ("expand, then contract" across two deploys).
- No automatic rollback: with migrations involved, a person should decide.

## Risks / Trade-offs
- **Building on the VPS slows the API while the build runs.** That is acceptable at launch scale. If it becomes a problem, switch to GHCR images; that is a contained change.
- **Brief downtime on each backend deploy**, a few seconds while `app` restarts. The app retries failed requests, so this is accepted.
- **A merge to `master` goes straight to production.** That is the stated goal. Required reviewers on the `production` environment can add a manual gate without code changes.
- **A broken `deploy.sh` merged to `master` can block every later deploy.** Recovery is manual over SSH with the admin user. The script is kept short, and task 1.2 adds `shellcheck` to the backend `pr.yml`.

## Migration Plan
1. Finish `launch-production-on-haloarunika` sections 1–3, then bring the stack up by hand once.
2. Create the `deploy` user, the read-only GitHub deploy keys, the CI key with its forced command, and the GitHub `production` environments.
3. Merge the workflows. Test with `workflow_dispatch` on the current `master` sha, then with a no-op merge.
