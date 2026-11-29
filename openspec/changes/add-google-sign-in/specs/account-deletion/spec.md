## ADDED Requirements

### Requirement: Account deletion removes sign-in identities
Deleting an account SHALL delete all of the user's `user_identities` rows, so the Google account can sign up afresh. It SHALL anonymise the user's `auth_events` rows by clearing `user_id`. While the `google_login` flag is on, `DELETE /user/me` SHALL require a valid re-auth token.

#### Scenario: Google account reusable after deletion
- **WHEN** a parent with a linked Google account deletes their account and then signs in with the same Google account
- **THEN** `POST /auth/google` SHALL return `needs_profile`
