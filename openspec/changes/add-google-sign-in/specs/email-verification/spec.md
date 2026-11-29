## ADDED Requirements

### Requirement: Proven verification is recorded separately from the grandfather flag
`parents` SHALL have a nullable `email_verified_at`. It SHALL be set when a verification token is consumed, when an account is created through Google sign-up, and when a Google account is linked by password confirmation. It SHALL be NULL for accounts that existed before this column was added, including those grandfathered as verified. Only accounts with `email_verified_at` set SHALL be eligible for automatic account linking. `email_verified` SHALL keep gating password-reset delivery exactly as before.

#### Scenario: Token consumption stamps the time
- **WHEN** a user consumes a valid verification token
- **THEN** `email_verified` SHALL be true and `email_verified_at` SHALL be set

#### Scenario: Grandfathered account keeps reset but not auto-link
- **WHEN** an account created before this change has `email_verified = true`
- **THEN** it SHALL still receive password-reset emails, and `email_verified_at` SHALL be NULL
