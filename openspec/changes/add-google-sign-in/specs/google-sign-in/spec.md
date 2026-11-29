## ADDED Requirements

### Requirement: Google ID tokens are verified server-side
`POST /auth/google` SHALL accept `{id_token}`. It SHALL verify the token's signature, issuer, expiry and audience (the configured Google web client ID), and SHALL identify the Google account by its `sub` claim, never by email. It SHALL reject a token whose `email_verified` claim is not true. The backend SHALL NOT store the ID token or any Google access or refresh token.

#### Scenario: Invalid token rejected
- **WHEN** the token has a wrong audience, a bad signature or has expired
- **THEN** the response SHALL be 401 with code `GOOGLE_TOKEN_INVALID`, and an `auth_events` row with result `rejected_token` SHALL be written

#### Scenario: Unverified Google email rejected
- **WHEN** the token is valid but `email_verified` is false
- **THEN** the response SHALL be 401 with code `GOOGLE_EMAIL_UNVERIFIED`, and no account SHALL be created or linked

#### Scenario: Server not configured
- **WHEN** `GOOGLE_WEB_CLIENT_ID` is not set
- **THEN** the response SHALL be 503

### Requirement: Google sign-in routes by identity, verified email, or new user
After verification, `POST /auth/google` SHALL decide the outcome in this order:
1. If a `google` identity with that `sub` exists, it SHALL return a session (`access_token`, `refresh_token`, `user_id`, `linked: false`) and update the identity's `last_used_at`.
2. Else, if a non-deleted parent has an email equal (case-insensitively) to the token email and `email_verified_at` is set, it SHALL insert a `google` identity with `linked_via = 'auto_link'`, return a session with `linked: true`, and send the "Google terhubung" email.
3. Else, if such a parent exists without `email_verified_at`, it SHALL return 409 with code `NEEDS_PASSWORD_TO_LINK`, a link ticket and the masked email.
4. Otherwise it SHALL return 200 with `needs_profile: true`, a sign-up ticket, and `prefill {name, email}`.

#### Scenario: Returning Google user
- **WHEN** a linked Google account signs in
- **THEN** a session SHALL be returned with `linked: false`

#### Scenario: Auto-link to a verified email account
- **WHEN** the Google email matches a parent whose `email_verified_at` is set, and the Google account is not yet linked
- **THEN** a `google` identity SHALL be created for that parent, the session SHALL have `linked: true`, the parent's existing data SHALL be unchanged, and a confirmation email SHALL be sent

#### Scenario: Grandfathered account is not auto-linked
- **WHEN** the Google email matches a parent with `email_verified = true` but `email_verified_at` NULL
- **THEN** the response SHALL be 409 `NEEDS_PASSWORD_TO_LINK`, and no identity SHALL be created

#### Scenario: New user
- **WHEN** neither the `sub` nor the email matches an account
- **THEN** the response SHALL be 200 with `needs_profile: true` and a sign-up ticket, and no row SHALL be written to `parents`

### Requirement: Linking an unverified email account requires its password
`POST /auth/google/link` SHALL accept `{link_ticket, password}`. With a valid, unspent link ticket and the correct password of the parent the ticket names, it SHALL insert a `google` identity with `linked_via = 'password_confirm'`, set `email_verified = true` and `email_verified_at`, spend the ticket and return a session with `linked: true`. Wrong passwords SHALL count toward the existing login lockout.

#### Scenario: Correct password links
- **WHEN** a valid link ticket and the right password are sent
- **THEN** the Google account SHALL be linked and a session returned

#### Scenario: Wrong password
- **WHEN** the password is wrong
- **THEN** the response SHALL be 401, no identity SHALL be created, and the ticket SHALL remain usable until it expires

### Requirement: Sign-up tickets are short-lived and single-use
A sign-up or link ticket SHALL be a signed token carrying the Google `sub`, email and name, a unique id, and its purpose. It SHALL expire after 15 minutes and SHALL be spent at most once. A ticket of one purpose SHALL NOT be accepted for another, nor as an access token. If single use cannot be enforced (Redis unavailable), ticket endpoints SHALL return 503.

#### Scenario: Ticket replay
- **WHEN** two `POST /auth/complete-signup` calls are made with the same ticket
- **THEN** exactly one SHALL succeed and the other SHALL return 409

#### Scenario: Expired ticket
- **WHEN** a ticket older than 15 minutes is presented
- **THEN** the response SHALL be 401 with code `TICKET_INVALID`

### Requirement: Completing Google sign-up creates the account in one transaction
`POST /auth/complete-signup` SHALL accept `{signup_ticket, full_name, child {name, gender, date_of_birth}, consent {terms_version, privacy_version, parental_version}}`. `consent` is required. In one transaction it SHALL create the parent (email from the ticket, `email_verified = true`, `email_verified_at = now()`, no password, no address, city or phone), a `google` identity with `linked_via = 'signup'`, one `user_consents` row per document with `channel = 'google_signup'`, and the child. It SHALL return 201 with a session. If the ticket's `sub` was linked in the meantime, or its email now belongs to an account, it SHALL return 409 and write nothing.

#### Scenario: Successful completion
- **WHEN** a valid ticket, a name, a child and all three consent versions are submitted
- **THEN** the parent, identity, three consent rows and the child SHALL exist, and a session SHALL be returned

#### Scenario: Missing consent
- **WHEN** `consent` is absent or lacks a version
- **THEN** the response SHALL be 400 and nothing SHALL be written

#### Scenario: Concurrent link
- **WHEN** the same Google `sub` became linked after the ticket was issued
- **THEN** the response SHALL be 409 and the ticket SHALL be spent

### Requirement: Users manage their sign-in methods
`GET /user/login-methods` SHALL list the user's methods (provider, masked identity, `linked_via`, `created_at`, `last_used_at`, `removable`) without secrets. `POST /user/login-methods/google {id_token}` SHALL link a Google account, or return 409 if that `sub` belongs to another user. `DELETE /user/login-methods/:provider` SHALL require a re-auth token and SHALL return 409 for the last method. Each link and unlink SHALL email the account address.

#### Scenario: Last method protected
- **WHEN** a Google-only user tries to remove `google`
- **THEN** the response SHALL be 409 with code `LAST_LOGIN_METHOD`, and the listing SHALL show it as not removable

#### Scenario: Google account taken
- **WHEN** a user links a Google account already linked to another parent
- **THEN** the response SHALL be 409 with code `GOOGLE_ACCOUNT_IN_USE`

### Requirement: Google-only users can add a password
`POST /user/password {new_password}` (at least 8 characters) SHALL set the parent's password and create the `password` identity for the parent's email. When a password already exists, it SHALL require a re-auth token.

#### Scenario: Google-only user creates a password
- **WHEN** a Google-only user sets a password
- **THEN** they SHALL be able to log in with their email and that password, and the listing SHALL show both methods

### Requirement: Sensitive actions require a recent re-auth
`POST /auth/reauth` SHALL accept `{password}` or `{id_token}`. A Google token is accepted only if its `sub` matches the user's linked Google identity. On success it SHALL return a `reauth_token` valid for 5 minutes, bound to the user. Unlinking a method, and deleting the account while the `google_login` flag is on, SHALL require this token in the `X-Reauth-Token` header. After 5 failed attempts the user SHALL be locked out of re-auth for 15 minutes.

#### Scenario: Different Google account
- **WHEN** a user re-authenticates with a Google account other than the linked one
- **THEN** the response SHALL be 401 and no token SHALL be issued

#### Scenario: Stale re-auth
- **WHEN** an unlink is attempted with a re-auth token older than 5 minutes, or with none
- **THEN** the response SHALL be 401 with code `REAUTH_REQUIRED`

### Requirement: Forgot password never reveals account type or existence
`POST /forgot-password` SHALL return the same response for every input. A verified password account SHALL receive the reset link (unchanged). An account with no `password` identity SHALL receive an email explaining how to sign in with Google and how to create a password afterwards. Unknown or unverified emails SHALL receive nothing. The endpoint SHALL also be limited to 3 requests per email per hour, in addition to the per-IP limit.

#### Scenario: Google-only account
- **WHEN** a Google-only parent requests a reset
- **THEN** the response SHALL be identical to any other request, and the Google-guidance email SHALL be sent instead of a reset link

### Requirement: Sign-in history is recorded and expires
Every server-side sign-in attempt (password login, Google login, link, re-auth) SHALL append an `auth_events` row with user (if known), provider, result, device, and a salted hash of the IP. A failure to write the row SHALL NOT fail the sign-in. Rows older than 90 days SHALL be deleted daily.

#### Scenario: Wrong password recorded
- **WHEN** a login fails with a wrong password for an existing account
- **THEN** an `auth_events` row with result `wrong_password` and that user id SHALL exist

#### Scenario: Retention
- **WHEN** the daily housekeeping runs
- **THEN** `auth_events` rows older than 90 days SHALL be deleted

### Requirement: Google login is behind a remote flag
The `app_feature_flags` row `google_login` SHALL be seeded off. While it is off, the Google sign-in, link, complete-signup and link-method endpoints SHALL return 403 with code `FEATURE_DISABLED`. Listing and removing methods, password re-auth and the admin API SHALL work regardless.

#### Scenario: Flag off
- **WHEN** `google_login` is disabled and `POST /auth/google` is called
- **THEN** the response SHALL be 403 `FEATURE_DISABLED`

### Requirement: Admins can inspect and unlink sign-in methods without secrets
The admin API SHALL expose a user's sign-in methods (Google `sub` masked), consent history including channel, and sign-in history. `DELETE /admin/users/:id/login-methods/google` SHALL require a non-empty `reason`, SHALL refuse to remove the last method (409), SHALL write an admin audit record, and SHALL email the user. No admin endpoint SHALL return a password hash or a Google token.

#### Scenario: Unlink without reason
- **WHEN** an admin unlinks Google with an empty reason
- **THEN** the response SHALL be 400 and nothing SHALL change

#### Scenario: Audited unlink
- **WHEN** an admin unlinks Google with a reason from a user who also has a password
- **THEN** the identity SHALL be removed, an audit row with the reason SHALL exist, and the user SHALL be emailed

### Requirement: Rate limits on Google endpoints
`POST /auth/google` SHALL be limited to 20 requests per minute per IP. `POST /auth/complete-signup` and `POST /auth/google/link` SHALL each be limited to 5 requests per 15 minutes per IP.

#### Scenario: Limit exceeded
- **WHEN** an IP sends a 21st `POST /auth/google` within a minute
- **THEN** the response SHALL be 429
