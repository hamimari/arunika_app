## ADDED Requirements
### Requirement: Merges to master deploy automatically after E2E passes
arunika-backend and arunika-backoffice SHALL each deploy to the production VPS when their `Merge` workflow completes successfully for a push to `master`. The deployed commit SHALL be the commit that workflow tested. No deploy SHALL start for a failed or cancelled Merge run, for a run started by `repository_dispatch`, or for any branch other than `master`.

#### Scenario: Passing merge is deployed
- **WHEN** a pull request is merged to `master` and that push's Merge workflow succeeds
- **THEN** the deploy workflow SHALL deploy that workflow run's `head_sha` to production

#### Scenario: Failing E2E blocks the deploy
- **WHEN** the Merge workflow for a push to `master` fails
- **THEN** no deploy SHALL run and production SHALL keep its current version

#### Scenario: Cross-repo dispatch does not redeploy the backend
- **WHEN** the backend's Merge workflow runs because of an `app-merged` or `backoffice-merged` dispatch
- **THEN** no backend deploy SHALL run

#### Scenario: Other branches are not deployed
- **WHEN** the backoffice Merge workflow succeeds for a push to `master-new` or `main`
- **THEN** no deploy SHALL run

### Requirement: Images are built on the VPS and only the changed service is replaced
The VPS SHALL deploy with the production compose files (`docker-compose.yml` with `docker-compose.prod.yml`), building images on the VPS. A backend deploy SHALL run pending Flyway migrations and recreate `app`. A backoffice deploy SHALL recreate `backoffice` only. Neither SHALL recreate `postgres` or `redis`. A deploy SHALL fail if the recreated service does not become healthy.

#### Scenario: Backend deploy runs migrations
- **WHEN** a backend commit that adds a migration is deployed
- **THEN** Flyway SHALL apply it before the new `app` container starts, and the database and Redis containers SHALL keep running

#### Scenario: Backoffice deploy leaves the API alone
- **WHEN** a backoffice commit is deployed
- **THEN** only the `backoffice` container SHALL be rebuilt and recreated

#### Scenario: Unhealthy service fails the deploy
- **WHEN** the new `app` container does not pass its health check
- **THEN** the deploy SHALL exit non-zero and the workflow run SHALL fail

### Requirement: Deploy access is limited to running the deploy script
CI SHALL reach the VPS over SSH as a dedicated deploy user. That user's key SHALL be restricted to a forced command that runs the deploy script. The script SHALL reject any request other than a service name (`backend` or `backoffice`) followed by a full commit sha, and SHALL refuse any commit that is not on `origin/master`. The workflow SHALL verify the VPS host key against a pinned value. SSH secrets SHALL be stored in a GitHub `production` environment. Production `.env` values SHALL NOT be stored in CI.

#### Scenario: Arbitrary command is refused
- **WHEN** the deploy key is used to run anything other than `<service> <40-char sha>`
- **THEN** the script SHALL exit non-zero without running it

#### Scenario: Commit not on master is refused
- **WHEN** a deploy is requested for a sha that is not an ancestor of `origin/master`
- **THEN** the script SHALL refuse it and leave the checkout unchanged

#### Scenario: Unknown host key aborts
- **WHEN** the VPS presents a host key that differs from the pinned one
- **THEN** the SSH connection SHALL fail and nothing SHALL be deployed

### Requirement: Only one deploy runs at a time
Deploys SHALL run one after another, both within a repo and across the two repos. Queued deploys SHALL NOT be cancelled.

#### Scenario: Backend and backoffice merge together
- **WHEN** a backend deploy and a backoffice deploy are triggered at the same moment
- **THEN** one SHALL wait for the other to finish before it changes anything on the VPS

### Requirement: Each deploy is verified
After a backend deploy, the workflow SHALL run the `tests/smoke` suite against `https://api.haloarunika.com`. After a backoffice deploy, it SHALL check that `https://admin.haloarunika.com` returns 200 with a `Strict-Transport-Security` header. A failed check SHALL fail the run. Every deploy SHALL be appended to a history log on the VPS with the service, the previous and new sha, and the result.

#### Scenario: Smoke test failure is visible
- **WHEN** the backend deploy completes but a smoke test fails
- **THEN** the workflow run SHALL be marked failed

#### Scenario: History is recorded
- **WHEN** any deploy finishes
- **THEN** `deploy-history.log` SHALL gain a line with the time, the service, the previous sha, the new sha and the result

### Requirement: Manual deploy and rollback
Each repo's deploy workflow SHALL support a manual run with a `ref` input. It SHALL deploy that commit through the same script and checks, provided the commit is on `master`.

#### Scenario: Rolling back to the previous commit
- **WHEN** an operator runs the deploy workflow manually with the sha of the last good release
- **THEN** that commit SHALL be checked out, built and deployed, and the smoke checks SHALL run against it
