## ADDED Requirements
### Requirement: Production domains
Production SHALL serve the landing site at `https://haloarunika.com`, the backoffice at `https://admin.haloarunika.com` and the backend API at `https://api.haloarunika.com`, all over HTTPS with certificates that renew automatically. `https://www.haloarunika.com` SHALL redirect permanently to `https://haloarunika.com`.

#### Scenario: All three sites are served over HTTPS
- **WHEN** each production URL is requested over HTTPS
- **THEN** it SHALL respond with a valid certificate and a `Strict-Transport-Security` header

#### Scenario: www redirects to the apex domain
- **WHEN** `https://www.haloarunika.com/terms.html` is requested
- **THEN** the response SHALL be a permanent redirect to `https://haloarunika.com/terms.html`

### Requirement: Data services are not exposed on the server's network
In production, Postgres and Redis SHALL NOT publish any host port. The API and backoffice containers SHALL listen on the loopback interface only and SHALL be reached from outside through the TLS reverse proxy.

#### Scenario: Database port is closed from the internet
- **WHEN** the production stack is started with `docker-compose.prod.yml` and port 5432 or 6380 of the VPS is probed from another machine
- **THEN** the connection SHALL be refused or time out

#### Scenario: API is reachable only through the proxy
- **WHEN** port 8080 of the VPS is probed from another machine
- **THEN** the connection SHALL fail, while `https://api.haloarunika.com/health` SHALL succeed

### Requirement: Browser origins allowed by the API are configurable
The API SHALL read allowed CORS origins from `CORS_ALLOWED_ORIGINS`, a comma-separated list, ignoring surrounding spaces and trailing slashes. When it is unset or empty, any origin SHALL be allowed. In production it SHALL list `https://admin.haloarunika.com` and `https://haloarunika.com`.

#### Scenario: Backoffice origin is allowed
- **WHEN** `CORS_ALLOWED_ORIGINS` lists the backoffice origin and a preflight request arrives from `https://admin.haloarunika.com`
- **THEN** the response SHALL carry `Access-Control-Allow-Origin: https://admin.haloarunika.com`

#### Scenario: Other origins get no CORS grant
- **WHEN** a preflight request arrives from an origin not in the list
- **THEN** the response SHALL NOT carry an `Access-Control-Allow-Origin` header

#### Scenario: Unset keeps development open
- **WHEN** `CORS_ALLOWED_ORIGINS` is unset
- **THEN** any origin SHALL be allowed

### Requirement: Clients target the production API by default
The mobile app's default `API_BASE_URL` SHALL be `https://api.haloarunika.com`, and a `--dart-define` SHALL still override it. The landing site SHALL call `https://api.haloarunika.com`, except when it is served from `localhost` or `127.0.0.1`, where it SHALL call `http://localhost:8080`. The backoffice production image SHALL be built with `VITE_API_BASE_URL=https://api.haloarunika.com`.

#### Scenario: Release build without a define
- **WHEN** the app is built without `--dart-define=API_BASE_URL`
- **THEN** its API requests SHALL go to `https://api.haloarunika.com`

#### Scenario: Landing on production
- **WHEN** `https://haloarunika.com` loads its product list
- **THEN** it SHALL fetch `https://api.haloarunika.com/premium/packs`

### Requirement: Landing site sends security headers
The landing site SHALL be served with `Content-Security-Policy`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy` and `Permissions-Policy` headers, and its CSP `connect-src` SHALL allow `https://api.haloarunika.com`.

#### Scenario: Headers present on the landing page
- **WHEN** `curl -I https://haloarunika.com/` is run
- **THEN** the response SHALL include each of the headers above

### Requirement: Production secrets and backups
The production `.env` SHALL use newly generated values for `DB_PASSWORD`, `REDIS_PASSWORD` and `JWT_SECRET` (at least 32 characters), SHALL NOT reuse development values, and SHALL NOT be committed. The seeded admin login SHALL be changed before or at first start. The database SHALL be backed up at least daily to storage off the VPS.

#### Scenario: Default credentials are not used
- **WHEN** the production configuration is reviewed
- **THEN** no value SHALL equal the `.env.example` placeholder or the seed's default admin password

#### Scenario: A backup can be restored
- **WHEN** the latest off-server backup is restored into a scratch Postgres
- **THEN** it SHALL contain the production schema and data up to the backup time

### Requirement: Media is served from a domain reachable in Indonesia
Content images and audio SHALL be served from `https://media.haloarunika.com` (an R2 custom domain), not from `r2.dev`, and stored media URLs SHALL use that domain.

#### Scenario: No r2.dev URLs remain
- **WHEN** the content tables are searched for `r2.dev`
- **THEN** no rows SHALL match
