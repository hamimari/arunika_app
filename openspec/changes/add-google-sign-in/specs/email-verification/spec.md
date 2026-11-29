## ADDED Requirements

### Requirement: Proven verification is recorded separately from the grandfather flag
`parents` SHALL have a nullable `email_verified_at`, set on token consumption, Google sign-up and password-confirmed Google linking, and NULL for accounts that predate it (including grandfathered ones). Only accounts with it set SHALL be eligible for automatic linking. `email_verified` SHALL keep gating password reset unchanged.

#### Scenario: Token consumption stamps the time
- **WHEN** a user consumes a valid verification token
- **THEN** `email_verified` SHALL be true and `email_verified_at` SHALL be set

#### Scenario: Grandfathered account keeps reset but not auto-link
- **WHEN** an account created before this change has `email_verified = true`
- **THEN** it SHALL still receive password-reset emails, and `email_verified_at` SHALL be NULL

### Requirement: Changing the account email drops verification
When `PUT /user` changes the account email (case-insensitively different), the backend SHALL set `email_verified = false` and `email_verified_at = NULL`, and SHALL update the password identity to the new address, unverified. A verification-state carry-over would let an account adopt an unused address and capture that person's Google sign-in through automatic linking.

#### Scenario: Email changed
- **WHEN** a verified parent changes their email to a different address
- **THEN** the account SHALL be unverified and SHALL NOT be eligible for automatic Google linking until the new address is verified

#### Scenario: Case-only change
- **WHEN** the new email differs only in letter case
- **THEN** verification SHALL be kept
