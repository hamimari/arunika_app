## Context
The RFC was written against an idealised schema: `users` with BIGINT ids, a new `user_consents` table, and families. The real backend (branch `cart`, rebased on `master`) differs in several ways:

- Accounts live in `parents`, with UUID ids. Account deletion **anonymises** the row instead of deleting it, so child tables use explicit deletes, not `ON DELETE CASCADE`.
- `user_consents` already exists (V60): `document` IN `TERMS`/`PRIVACY`/`PARENTAL`, `version`, `accepted_at`, `ip_address`, `user_agent`. The build brief says to extend it.
- `parents.password` and `parents.city` are `NOT NULL`. `address` is already nullable. `phone_number` is nullable and has no unique constraint.
- V55 set `email_verified = true` on **every** account that existed then, including ones that never proved control of their address.
- Redis is in the stack: rate limiting, login lockout and the JWT blacklist already use it. `miniredis` is used in tests.
- Families, invites and pregnancy profiles (Keluarga RFC) are not on `master` or `cart`.
- Auth routes live under `/auth`, authenticated user routes under `/user`, and forgot password is `POST /forgot-password`. The app uses all of these today.
- There is no Prometheus. Observability is `slog`. `main.go` already has a daily ticker for housekeeping.

## Goals / Non-Goals
- Goals: PRD R2, R3 (born child), R4, R5, R6, R7 (delete + unlink), R8.1 and backoffice B1–B6 on the backend. Do it without account takeover and without leaking which emails are registered.
- Non-Goals: Apple sign-in, families/invites/pregnancy (Keluarga), and transfer-Pemilik re-auth.

## Decisions

**D1 — Fit the RFC schema to the real one.**
- `user_identities.id` is a UUID, and `user_id UUID REFERENCES parents(id)` has no cascade. `AccountDeletionService` deletes identities explicitly, like consents.
- `UNIQUE (provider, provider_subject)` and `UNIQUE (user_id, provider)`. For `provider = 'password'`, `provider_subject = lower(email)`.

**D2 — Extend `user_consents`; do not add a second table.**
- Add `channel VARCHAR(20)` with `CHECK (channel IN ('email_signup','google_signup','invite','in_app'))`, nullable for old rows. Backfill existing rows to `'email_signup'`, as the RFC asks, except rows written by `POST /user/consent`, which cannot be told apart. Those get `email_signup` as well, and the backfill is documented in the migration.
- New rows always set a channel: `POST /user/consent` writes `in_app`.
- The RFC's `child_data` kind is our existing `PARENTAL` document, so the documents stay as they are.
- `complete-signup` reuses `ConsentInput`, so it needs all three versions and accepts the same request shape as email sign-up.

**D3 — Auto-link only on proof of verification, not on the V55 grandfather flag.** *(security)*
Auto-linking on `email_verified = true` would let anyone who registered a victim's address before V55 capture the victim's later Google sign-in: they would keep the password, and the victim's data would land in their account. This is the pre-hijacking attack the PRD's "linking is safe" claim rules out.
- Add `parents.email_verified_at TIMESTAMPTZ NULL`.
- Set it when a verification token is consumed, and at Google sign-up (Google verified the address).
- Leave it `NULL` for every existing row. Auto-link (R2.3) requires `email_verified_at IS NOT NULL`. Any other email match takes the R2.4 path (password once).
- Cost: users who verified via token between V55 and now are also asked for their password once. Product has not shipped a public build yet, so the user base is small.
- `email_verified` keeps its current meaning (it gates password reset), so V55 behaviour is unchanged.

**D4 — Completing the R2.4 link.**
- `/auth/google` returns `409 {code: NEEDS_PASSWORD_TO_LINK, link_ticket, email_masked}`.
- `POST /auth/google/link {link_ticket, password}` checks the password through the existing login lockout. It then inserts the google identity (`linked_via = 'password_confirm'`), sets `email_verified = true` and `email_verified_at = now()` (Google vouched for the address and the user knows the password), and returns a session with `linked: true`.
- The 409 reveals that the email has an account. Only the holder of a Google-verified token for that address can see it, which is the mailbox owner, so nothing leaks.

**D5 — Tickets.**
- Sign-up and link tickets are HS256 JWTs signed with `JWT_SECRET` and a distinct `typ` claim (`google_signup` / `google_link`), so they cannot be swapped for each other or for access tokens. Each lasts 15 minutes and carries `sub`, `email`, `name` and a random `jti`.
- Single use: `SET NX` of `ticket:<jti>` in Redis when the ticket is spent. If Redis is unavailable, ticket endpoints **fail closed** (503), because single use cannot be guaranteed. This answers the RFC's open question: Redis.
- `complete-signup` also re-checks inside its transaction that the `sub` is still unlinked. The unique index is the last line of defence; a violation returns 409.

**D6 — Google token verification behind an interface.**
`GoogleTokenVerifier` has a single method, `Verify(ctx, token) (GoogleClaims, error)`. Production verifies RS256 tokens against Google's JWKS (`https://www.googleapis.com/oauth2/v3/certs`) with `golang-jwt` (already a dependency), checking signature, `aud` = `GOOGLE_WEB_CLIENT_ID`, `iss` and `exp`. Keys are cached per `Cache-Control`; an unknown `kid` refetches at most once a minute, and a stale key is served if Google is unreachable. *(Implementation note: the RFC named `google.golang.org/api/idtoken`; it was not used because it pulls in the Google API client tree for one call, and the backend already talks to Google over plain HTTP. The checks are the same.)* Unit tests use a fake; API tests point `GOOGLE_CERTS_URL` at `fixtures.FakeGoogle`, which signs real tokens. No test needs a Google credential. If `GOOGLE_WEB_CLIENT_ID` is unset, the endpoints return 503 and the server logs it at startup.

**D7 — Password storage for Google-only accounts.**
Drop `NOT NULL` on `parents.password`, but Google-only parents keep `''` (the Go model is a plain `string`, and scanning `NULL` into it fails). `CheckPassword('')` is always false. The **`password` identity row** is the source of truth for "has a password". `POST /user/password` writes the hash and creates that row.

**D8 — Email sign-up.**
`address`, `city` and `phone_number` become optional (drop `NOT NULL` on `city`; `phone_number` is already nullable). The "phone already taken" check runs only when a phone is sent, so many accounts can have no phone. Email sign-up adds a `password` identity (`linked_via = 'signup'`) and stamps `channel = 'email_signup'` on its consent rows.

**D9 — Routes follow the existing groups, not the RFC's `/me`.**
`/auth/google`, `/auth/google/link`, `/auth/complete-signup` and `/auth/reauth`, plus `/user/login-methods[...]` and `/user/password`. Forgot password stays at `POST /forgot-password` with its current 200 response (the app depends on it), plus a per-email limit.

**D10 — Re-auth.**
`POST /auth/reauth` takes `{id_token}` (which must match the user's linked Google `sub`) or `{password}`, and returns `reauth_token`: a 5-minute JWT with `typ = reauth` and `sub = user`. Sensitive endpoints read it from the `X-Reauth-Token` header. Covered: unlink and `DELETE /user/me` (R7.1), and `POST /user/password` when a password already exists. Failures count toward a per-user lockout (5 tries, then 15 minutes), reusing `loginLockout` with scope `reauth`.

> ⚠️ **Requiring re-auth on `DELETE /user/me` breaks the current app's delete flow until the app ships R7.** Recommend gating it on the `google_login` flag: re-auth is required only while the flag is on.

**D11 — Feature flag.**
Seed `app_feature_flags('google_login', …, is_enabled = FALSE)`. While it is off:
- `/auth/google`, `/auth/google/link`, `/auth/complete-signup` and `POST /user/login-methods/google` return `403 FEATURE_DISABLED`.
- Listing and unlinking methods, re-auth by password, and the admin API keep working.

**D12 — `auth_events`.**
Columns: `id`, `user_id UUID NULL`, `provider`, `result` (`success | cancelled | wrong_password | rejected_token | locked | error`), `reason`, `device` (user-agent, truncated to 128), `ip_hash` (SHA-256 of IP + `JWT_SECRET`), `created_at`.
- Written best-effort, so a write failure never fails a login.
- The daily ticker deletes rows older than 90 days.
- Account deletion sets `user_id = NULL` (anonymised, as in the RFC).
- `cancelled` is client-side only, so the server never records it.

**D13 — Observability.**
Structured `slog` lines `event=auth_google result=ok|new|auto_link|needs_password|rejected|error`, and the same for `auth_complete_signup` and `auth_forgot type=reset|google_only|unknown|unverified`. Emails are masked as `a•••@gmail.com`, and tokens never appear in logs. Counters and alerts can be derived from these logs later; Prometheus is out of scope.

**D14 — Admin API (for the backoffice page).** Behind the existing admin auth and role middleware:
- `GET /admin/users/:id/login-methods`
- `GET /admin/users/:id/consents`
- `GET /admin/users/:id/auth-events`
- `DELETE /admin/users/:id/login-methods/google {reason}`. The reason is required. The call is audited via `AuditService`, emails the user, and returns 409 for the last method.

Google `sub` is masked in responses (last 4 digits shown). Search (B1) reuses `GET /admin/users?q=`; the only addition is user id. "Kirim reset password" (B3) reuses `ForgotPassword`.

## Risks / Trade-offs
- **D3 friction for existing users.** Mitigation: count how many exist before launch (PRD risk 3).
- **Tickets fail closed when Redis is down.** Acceptable: login via an already-linked Google account does not need a ticket.
- **Dropping `NOT NULL` on `password` and `city`.** Mitigation: every read path is checked; `CheckPassword` already fails safely on `''`.

## Migration Plan
`V75__add_google_sign_in.sql`, idempotent (`IF NOT EXISTS`, guarded `DO` blocks). It:
1. Creates `user_identities` and `auth_events`.
2. Adds `user_consents.channel` and backfills it.
3. Adds `parents.email_verified_at`.
4. Drops `NOT NULL` on `password` and `city`.
5. Inserts one `password` identity per existing non-deleted parent (`linked_via = 'migration'`, `email_verified` copied), using `ON CONFLICT DO NOTHING`.
6. Seeds the `google_login` flag, off.

Rollback: the flag stays off. The schema changes are additive, apart from the dropped `NOT NULL` constraints, which are harmless to keep.

## Resolved
- D14: admin API is in this backend PR (owner, 2026-11-29).
- D8: phone number is optional on email sign-up (owner, 2026-11-29).
- D3: a one-time password prompt for existing accounts is accepted (owner, 2026-11-29).
- D10: re-auth on `DELETE /user/me` is required only while `google_login` is on (owner, 2026-11-29).

## Open Questions
None.
