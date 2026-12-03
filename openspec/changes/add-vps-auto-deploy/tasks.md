Prerequisite: `launch-production-on-haloarunika` sections 1–3 are done. Sections 1 and 2 can run in parallel; section 3 needs both.

## 1. Code (repos)
- [x] 1.1 Backend: `deploy/deploy.sh`. Steps:
  - parse `SSH_ORIGINAL_COMMAND` (or `$@`), allowlisting `backend|backoffice` and a 40-char sha;
  - wrap the body in `main`, run it under `flock`, `set -euo pipefail`;
  - fetch `origin master`, check ancestry, `checkout --detach`;
  - run the service-scoped `compose up --build`, then wait for the container to be healthy;
  - append to the history log and prune.
- [x] 1.2 Backend: run `shellcheck deploy/deploy.sh` in `pr.yml`
- [x] 1.3 Backend: `.github/workflows/deploy.yml`. Covers:
  - triggers: `workflow_run` on `Merge (cross-system E2E)`, plus `workflow_dispatch` with a `ref` input;
  - guards: success, push and `master`;
  - `environment: production`, `concurrency: deploy-production`, `permissions: contents: read`;
  - plain `ssh` with the pinned `known_hosts`, sending `backend <sha>`;
  - then the smoke tests against `https://api.haloarunika.com`.
- [x] 1.4 Backoffice: `.github/workflows/deploy.yml`. Same shape, triggered by `Merge (admin E2E)` and sending `backoffice <sha>`. The check afterwards is the `curl -fsSI` on `https://admin.haloarunika.com` for status 200 and HSTS.
- [x] 1.5 Test the script locally against a throwaway clone: a bad command is rejected; a non-master sha is rejected; a valid sha checks out and calls compose (stub `docker` on `PATH`); two parallel runs serialise
- [x] 1.6 `actionlint` passes on both new workflows
- [x] 1.7 READMEs (backend and backoffice): how auto-deploy works, the required secrets, manual deploy and rollback, and why migrations must stay backward-compatible

## 2. VPS and GitHub setup (manual)
- [ ] 2.1 Create the `deploy` user in the `docker` group, give it ownership of `/opt/arunika`, and make sure it can read `.env`
- [ ] 2.2 Add a read-only GitHub deploy key for each repo; switch the VPS remotes to SSH; `git fetch` works as `deploy`
- [ ] 2.3 Generate the CI ed25519 key. Add it to `~deploy/.ssh/authorized_keys` with `command="/opt/arunika/arunika-backend/deploy/deploy.sh",no-pty,no-port-forwarding,no-agent-forwarding,no-X11-forwarding`
- [ ] 2.4 Record the host key: `ssh-keyscan -t ed25519 <vps>`, and check it against the server's own fingerprint
- [ ] 2.5 In each repo, create a GitHub environment `production` (deploys from `master` only). Add `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_SSH_KEY` and `DEPLOY_KNOWN_HOSTS`. In the backend, optionally add `SMOKE_CANARY_EMAIL` and `SMOKE_CANARY_PASSWORD`.
- [ ] 2.6 Optional: add required reviewers to `production` if a manual approval gate is wanted

## 3. Rollout checks
- [ ] 3.1 Manual backend deploy (`workflow_dispatch`, current `master`): green, smoke tests pass, history line written
- [ ] 3.2 Manual backoffice deploy: green, `admin.haloarunika.com` serves the build
- [ ] 3.3 Merge a no-op PR in each repo; the deploy starts by itself after E2E and succeeds
- [ ] 3.4 A cross-repo dispatch run of the backend Merge workflow does not trigger a deploy
- [ ] 3.5 With the deploy key, `ssh deploy@vps 'id'` is refused by the script
- [ ] 3.6 Rollback drill: deploy the previous sha by hand, then deploy `master` again
