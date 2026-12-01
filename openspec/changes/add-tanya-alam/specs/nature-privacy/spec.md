## ADDED Requirements

### Requirement: Parental consent before first use
Upload and identify SHALL respond 403 `CONSENT_REQUIRED` until the account has accepted the current version of the `NATURE_PHOTOS` consent, recorded in `user_consents`. `POST /nature/consent` with `{version}` SHALL record it with IP and user agent.

#### Scenario: No consent yet
- **WHEN** an account without `NATURE_PHOTOS` consent calls identify
- **THEN** the response SHALL be 403 `CONSENT_REQUIRED`

#### Scenario: Consent recorded
- **WHEN** the parent accepts version 1
- **THEN** a `user_consents` row with document `NATURE_PHOTOS` and version 1 SHALL exist and identify SHALL be allowed

### Requirement: Temporary photo retention
Uploaded photos SHALL be deleted within 24 hours and `identifications.photo_key` SHALL be cleared. Provider candidates SHALL be reduced to the chosen species after 90 days. Journal photos SHALL stay on the phone.

#### Scenario: Temp photo expires
- **WHEN** an uploaded photo is 24 hours old
- **THEN** the object SHALL be deleted and `photo_key` SHALL be null

### Requirement: Danger events and refusals recorded
Every `no_touch` or `poison_eat` answer and every refused capture (face, not nature, reported by the app without the image) SHALL be stored per child so a parent view can show them.

#### Scenario: Refused capture reported
- **WHEN** the app reports a face refusal
- **THEN** a `refused_captures` row with reason `face` and no image SHALL be stored

### Requirement: Account deletion covers Tanya Alam
Deleting an account SHALL delete every Tanya Alam row and stored photo of its children, including badges, missions, quota, identifications and journal entries.

#### Scenario: Account deleted
- **WHEN** an account with Tanya Alam data is deleted
- **THEN** no row in the nature tables or `child_badges` SHALL reference its children
