## ADDED Requirements

### Requirement: Tanya Alam terms accepted at purchase
Before a Tanya Alam purchase starts, the parent SHALL accept the Tanya Alam terms, recorded in `user_consents` with document `TANYA_ALAM`, the terms version, IP and user agent. Upload and identify SHALL respond 403 `CONSENT_REQUIRED` when the account's accepted version is older than the current one. The Kebijakan Privasi version and other users' consent SHALL NOT change.

#### Scenario: Consent recorded with purchase
- **WHEN** a parent ticks the terms and starts the purchase
- **THEN** a `TANYA_ALAM` consent row SHALL exist before the store purchase begins

#### Scenario: Premium subscriber asked once
- **WHEN** a parent with Akses Premium and no `TANYA_ALAM` consent opens Tanya Alam behind the parental gate
- **THEN** the terms and checkbox SHALL be shown with no price and no purchase button, and accepting SHALL record the consent

#### Scenario: Non-buyer not asked
- **WHEN** a parent who never bought Tanya Alam opens the app after this release
- **THEN** no consent screen SHALL be shown

#### Scenario: Terms updated
- **WHEN** the terms version is raised and a buyer calls identify
- **THEN** the response SHALL be 403 `CONSENT_REQUIRED`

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
