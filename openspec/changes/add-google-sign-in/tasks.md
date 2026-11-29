## 1. Backend — data (arunika-backend, branch `feat/google-sign-in` on `cart` rebased onto `master`)
- [ ] 1.1 Save the PRD and RFC under `docs/prd/` and `docs/rfc/`
- [ ] 1.2 Write migration `V71__add_google_sign_in.sql`: create `user_identities` and `auth_events`; add `user_consents.channel` and backfill it; add `parents.email_verified_at`; drop `NOT NULL` on `parents.password` and `parents.city`; backfill one `password` identity per parent; seed the `google_login` flag (off)
- [ ] 1.3 Add models `UserIdentity` and `AuthEvent`; add `Parent.EmailVerifiedAt` and `UserConsent.Channel`
- [ ] 1.4 DB tests (`tests/db`): migration is idempotent, backfill is correct, unique constraints hold

## 2. Backend — Google sign-in
- [ ] 2.1 Add `GoogleTokenVerifier` interface, an `idtoken` implementation and a test fake; add `google.golang.org/api`; add `GOOGLE_WEB_CLIENT_ID` to `.env.example`
- [ ] 2.2 Add signup/link tickets (HS256, `typ` claim, 15 min) with single-use enforced in Redis, failing closed
- [ ] 2.3 Implement `POST /auth/google`: the linked, auto-link, needs-password and new-user branches, plus emails
- [ ] 2.4 Implement `POST /auth/google/link` (password confirm, login lockout)
- [ ] 2.5 Implement `POST /auth/complete-signup` (one transaction, 409 on race, consents with `channel = 'google_signup'`)
- [ ] 2.6 Unit tests for every `/auth/google` branch, wrong audience and expired token, the ticket replay race, and handler status codes

## 3. Backend — methods, re-auth, forgot password, sign-up changes
- [ ] 3.1 Implement `POST /auth/reauth` and a re-auth check helper (`X-Reauth-Token`)
- [ ] 3.2 Implement `GET /user/login-methods`, `POST /user/login-methods/google`, `DELETE /user/login-methods/:provider` and `POST /user/password`, with link/unlink emails
- [ ] 3.3 `DELETE /user/me`: require re-auth while `google_login` is on; delete identities and anonymise `auth_events`
- [ ] 3.4 Forgot password: send the Google-only guidance email; add the per-email limit
- [ ] 3.5 Email sign-up: make `address` and `city` optional; write a `password` identity; set `channel = 'email_signup'`. `POST /user/consent` writes `channel = 'in_app'`
- [ ] 3.6 Email verification: set `email_verified_at` when a token is consumed
- [ ] 3.7 Record `auth_events` on password login, Google, link and re-auth; prune rows older than 90 days in the daily ticker
- [ ] 3.8 Feature flag gate (403 `FEATURE_DISABLED`) and rate limits
- [ ] 3.9 Unit and handler tests for 3.1–3.8

## 4. Backend — admin API
- [ ] 4.1 Add `GET /admin/users/:id/login-methods`, `/consents` and `/auth-events`
- [ ] 4.2 Add `DELETE /admin/users/:id/login-methods/google` (reason required, audit, email, last-method guard)
- [ ] 4.3 Tests

## 5. Backend — contract and wrap-up
- [ ] 5.1 Add every new endpoint and schema to `openapi.yaml`; contract test passes
- [ ] 5.2 Write API tests in `tests/api` using the stub verifier (run in CI)
- [ ] 5.3 Keep `gofmt` clean, `go vet` clean, unit suites green, coverage ratchet not lowered
- [ ] 5.4 Update `STATUS.md`; push `feat/google-sign-in`; open the PR, listing what was not run locally

## 6. Backoffice (separate PR)
- [ ] 6.1 Akun pengguna page (B1–B7) on top of the admin API

## 7. App (separate PR, after the backend `openapi.yaml` is merged)
- [ ] 7.1 Add `google_sign_in` 7.x, initialised with `serverClientId` from `--dart-define`; sign out of Google on logout
- [ ] 7.2 Add Google buttons on Masuk, Daftar and Lupa password; handle cancel and errors (R1)
- [ ] 7.3 Add the Lengkapi profil screen and `CompleteSignupCubit`; add the link-with-password dialog (R2.4)
- [ ] 7.4 Show the one-time linked dialog on Beranda
- [ ] 7.5 Add the Keamanan akun screen with `LoginMethodsCubit` and the re-auth step; send re-auth on account deletion
- [ ] 7.6 Remove address and city from Daftar
- [ ] 7.7 Write tests; rely on CI for analyze and tests
