# Change: Add "Masuk dengan Google" (Google sign-up, login and account linking)

## Why
Email sign-up asks for eight inputs and then an email-verification step, and parents drop out before they reach the app. Parents on Android should be able to sign up and log in with their Google account, and existing email users should be able to add Google without ending up with a second account. Sources: `arunika-backend/docs/prd/masuk-dengan-google.md` and `arunika-backend/docs/rfc/masuk-dengan-google.md`.

## What Changes
- **Backend — Google login.** New `POST /auth/google` verifies a Google ID token (audience = web client ID). Depending on the account it returns one of three things: a normal session (account already linked), a session with `linked: true` (auto-linked to a verified email account), or `needs_profile` with a 15-minute single-use sign-up ticket.
- **Backend — finishing sign-up.** New `POST /auth/complete-signup` spends the ticket. In one transaction it creates the parent, the Google identity, the consent rows and the first child.
- **Backend — linking an unverified email account (PRD R2.4).** When the matching email account is not verified, `/auth/google` returns `409 NEEDS_PASSWORD_TO_LINK` with a link ticket. New `POST /auth/google/link` takes `{link_ticket, password}` and links the accounts. The RFC requires this step but does not define an endpoint for it.
- **Backend — sign-in methods (Keamanan akun).** `GET /user/login-methods`, `POST /user/login-methods/google`, `DELETE /user/login-methods/:provider`, `POST /user/password` and `POST /auth/reauth` (5-minute re-auth token). The last remaining method cannot be removed.
- **Backend — data.** New `user_identities` table, backfilled with one `password` identity per existing parent. `user_consents` is **extended** with a `channel` column; no second consent table is created. New `auth_events` table holds sign-in history for 90 days. `parents.password` and `parents.city` become nullable. New `parents.email_verified_at` column; only accounts that have it set may auto-link.
- **Backend — email sign-up.** `address`, `city` and `phone_number` become optional. Email sign-up also writes a `password` identity and consent rows with `channel = 'email_signup'`.
- **Backend — forgot password.** The response is unchanged for every input. Google-only accounts get a "sign in with Google" email instead of a reset link.
- **Backend — notification emails.** "Google terhubung" on auto-link and link, and "metode masuk dilepas" on unlink.
- **Backend — feature flag.** `google_login` row in `app_feature_flags`, default off. The Google endpoints return `403 FEATURE_DISABLED` while it is off.
- **Backend — admin API for Akun pengguna** (backoffice B1–B5): sign-in methods, consents with their channel, sign-in history, and "Lepas tautan" with a required reason (audited and emailed).
- **App** (separate PR, after the backend). `google_sign_in` 7.x, Google buttons on Masuk, Daftar and Lupa password, a Lengkapi profil screen, the one-time linked dialog, Keamanan akun with re-auth, address removed from Daftar, and Google sign-out on logout.
- **Backoffice** (separate PR). New Akun pengguna page.
- **BREAKING (DB):** `parents.password` and `parents.city` drop `NOT NULL`. Code that assumes every parent has a password must check for a `password` identity instead.

## Not in this change (depends on Keluarga + Mode Anak, which is not on `master`)
Families, Pemilik, invites (`invite_code`, PRD R3.7) and "Sedang hamil" children (R3.3) need tables from the Keluarga RFC. For now `complete-signup` creates a parent and one born child, matching today's email sign-up. When Keluarga lands, it adds the family/invite branch to `complete-signup`. "Transfer Pemilik" re-auth (R7.1) also ships with Keluarga.

## Impact
- Affected specs: `google-sign-in` (ADDED, new capability), `parental-consent` (ADDED), `email-verification` (ADDED), `account-deletion` (ADDED)
- Affected code:
  - `arunika-backend`: migration `V71__add_google_sign_in.sql`; `models/user_identity.go`, `models/auth_event.go`, changes to `models/parent.go` and `models/user_consent.go`; `services/google_auth_service.go`, `services/google_verifier.go`, `services/purpose_token.go`, `services/identity_store.go`, `services/login_methods_service.go`, `services/auth_event_service.go`; changes to `auth_service.go`, `consent_service.go`, `account_deletion_service.go` and `email_service.go`; `handlers/google_auth_handler.go`, `handlers/login_methods_handler.go`, `handlers/admin_login_methods_handler.go`; `routes/router.go`, `registry/registry.go`, `main.go` (daily prune), `openapi.yaml`; new email templates; tests in `services`, `handlers`, `tests/db`, `tests/api` and `tests/contract`. No new dependency (tokens are verified against Google's JWKS with the existing `golang-jwt`). New env var `GOOGLE_WEB_CLIENT_ID`.
  - `arunika_app` (later PR): auth bloc, new screens, router, `pubspec.yaml`.
  - `arunika-backoffice` (later PR): Akun pengguna page.
