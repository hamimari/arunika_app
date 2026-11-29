## ADDED Requirements

### Requirement: Consent records the channel it came from
`user_consents` SHALL have a `channel` column (`email_signup`, `google_signup`, `invite`, `in_app`). Every new consent row SHALL set it: email sign-up writes `email_signup`, Google sign-up writes `google_signup`, and `POST /user/consent` writes `in_app`. Rows that existed before the column was added SHALL be backfilled to `email_signup`. The table SHALL remain append-only and SHALL remain the single consent table.

#### Scenario: Google sign-up consent
- **WHEN** a parent completes Google sign-up with all three versions
- **THEN** three `user_consents` rows SHALL exist with `channel = 'google_signup'`

#### Scenario: Re-consent channel
- **WHEN** a signed-in user calls `POST /user/consent`
- **THEN** the appended rows SHALL have `channel = 'in_app'`

### Requirement: Email sign-up no longer requires address or phone
`POST /auth/signup` SHALL accept a request without `address`, `city` or `phone_number`, and SHALL store them only when provided. The phone-taken check SHALL run only when a phone is provided. `PUT /user` SHALL likewise accept a profile without them.

#### Scenario: Sign-up without address
- **WHEN** an email sign-up omits `address`, `city` and `phone_number`
- **THEN** the account SHALL be created
