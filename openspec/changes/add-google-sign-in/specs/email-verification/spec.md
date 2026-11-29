## ADDED Requirements

### Requirement: Proven verification is recorded separately from the grandfather flag
`parents` SHALL have a nullable `email_verified_at`, set on token consumption, Google sign-up and password-confirmed Google linking, and NULL for accounts that predate it (including grandfathered ones). Only accounts with it set SHALL be eligible for automatic linking. `email_verified` SHALL keep gating password reset unchanged.

#### Scenario: Token consumption stamps the time
- **WHEN** a user consumes a valid verification token
- **THEN** `email_verified` SHALL be true and `email_verified_at` SHALL be set

#### Scenario: Grandfathered account keeps reset but not auto-link
- **WHEN** an account created before this change has `email_verified = true`
- **THEN** it SHALL still receive password-reset emails, and `email_verified_at` SHALL be NULL
