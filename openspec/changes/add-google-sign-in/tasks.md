## 1. Backend — data (arunika-backend, branch `feat/google-sign-in` on `cart` rebased onto `master`)
- [x] 1.1 Save the PRD and RFC under `docs/prd/` and `docs/rfc/`
- [x] 1.2 Write migration `V75__add_google_sign_in.sql`: create `user_identities` and `auth_events`; add `user_consents.channel` and backfill it; add `parents.email_verified_at`; drop `NOT NULL` on `parents.password` and `parents.city`; backfill one `password` identity per parent; seed the `google_login` flag (off)
- [x] 1.3 Add models `UserIdentity` and `AuthEvent`; add `Parent.EmailVerifiedAt` and `UserConsent.Channel`
- [x] 1.4 DB tests (`tests/db`): migration is idempotent, backfill is correct, unique constraints hold

## 2. Backend — Google sign-in
- [x] 2.1 Add `GoogleTokenVerifier` interface, an `idtoken` implementation and a test fake; verify against Google's JWKS with `golang-jwt` (no new dependency); add `GOOGLE_WEB_CLIENT_ID` to `.env.example`
- [x] 2.2 Add signup/link tickets (HS256, `typ` claim, 15 min) with single-use enforced in Redis, failing closed
- [x] 2.3 Implement `POST /auth/google`: the linked, auto-link, needs-password and new-user branches, plus emails
- [x] 2.4 Implement `POST /auth/google/link` (password confirm, login lockout)
- [x] 2.5 Implement `POST /auth/complete-signup` (one transaction, 409 on race, consents with `channel = 'google_signup'`)
- [x] 2.6 Unit tests for every `/auth/google` branch, wrong audience and expired token, the ticket replay race, and handler status codes

## 3. Backend — methods, re-auth, forgot password, sign-up changes
- [x] 3.1 Implement `POST /auth/reauth` and a re-auth check helper (`X-Reauth-Token`)
- [x] 3.2 Implement `GET /user/login-methods`, `POST /user/login-methods/google`, `DELETE /user/login-methods/:provider` and `POST /user/password`, with link/unlink emails
- [x] 3.3 `DELETE /user/me`: require re-auth while `google_login` is on; delete identities and anonymise `auth_events`
- [x] 3.4 Forgot password: send the Google-only guidance email; add the per-email limit
- [x] 3.5 Email sign-up: make `address` and `city` optional; write a `password` identity; set `channel = 'email_signup'`. `POST /user/consent` writes `channel = 'in_app'`
- [x] 3.6 Email verification: set `email_verified_at` when a token is consumed; `PUT /user` resets verification when the email changes, and phone/address/city are optional there
- [x] 3.7 Record `auth_events` on password login, Google, link and re-auth; prune rows older than 90 days in the daily ticker
- [x] 3.8 Feature flag gate (403 `FEATURE_DISABLED`) and rate limits
- [x] 3.9 Unit and handler tests for 3.1–3.8

## 4. Backend — admin API
- [x] 4.1 Add `GET /admin/users/:id/login-methods`, `/consents` and `/auth-events`
- [x] 4.2 Add `DELETE /admin/users/:id/login-methods/google` (reason required, audit, email, last-method guard)
- [x] 4.3 Tests

## 5. Backend — contract and wrap-up
- [x] 5.1 Add every new endpoint and schema to `openapi.yaml`; contract test passes
- [x] 5.2 Write API tests in `tests/api` using the stub verifier (run in CI)
- [x] 5.3 Keep `gofmt` clean, `go vet` clean, unit suites green, coverage ratchet not lowered
- [x] 5.4 Update `STATUS.md`; push `feat/google-sign-in`; open the PR, listing what was not run locally

## 6. Backoffice (separate PR)
- [x] 6.1 Akun pengguna page (B1–B6) on the user detail page, on top of the admin API. Backend adds search by user ID (B1) and `POST /admin/users/:id/password-reset` for "Kirim reset password" (B3, audited). B7 (family member list) waits for Keluarga.

## 7. App (separate PR, after the backend `openapi.yaml` is merged)
- [x] 7.1 Add `google_sign_in` 7.x, initialised with `serverClientId` from `--dart-define=GOOGLE_SERVER_CLIENT_ID`; sign out of Google on logout. Google UI shows only while `google_login` is on and the client ID is set
- [x] 7.2 Add Google buttons on Masuk, Daftar and Lupa password; handle cancel and errors (R1)
- [x] 7.3 Add the Lengkapi profil screen and `CompleteSignupCubit`; add the link-with-password dialog (R2.4). Consent uses the same two checkboxes as email sign-up; Sedang hamil waits for Keluarga
- [x] 7.4 Show the one-time linked dialog on Beranda
- [x] 7.5 Add the Keamanan akun screen with `LoginMethodsCubit` and the re-auth step; send re-auth on account deletion
- [x] 7.6 Remove address and city from Daftar
- [x] 7.7 Write tests; rely on CI for analyze and tests

## 8. Release
- [ ] 8.1 Device test with the flag on in staging: new Google user, auto-link, link with password, Keamanan akun, delete account with re-auth, logout signs out of Google
- [ ] 8.2 Regression test with the flag off: email sign-up (no address/city), login, Lupa password, delete account
- [ ] 8.3 Ops: Web + Android OAuth clients per environment (debug, upload and Play App Signing SHA-1); set `GOOGLE_WEB_CLIENT_ID` on the backend and `GOOGLE_SERVER_CLIENT_ID` in the release build
- [ ] 8.4 Turn `google_login` on
