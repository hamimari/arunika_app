## ADDED Requirements

### Requirement: Consent through the Kebijakan Privasi
Tanya Alam processing SHALL be described in the Kebijakan Privasi, and its privacy version SHALL be raised so every existing account is asked to consent again (`consent_required`). Upload and identify SHALL respond 403 `CONSENT_REQUIRED` while the account's consent is outdated. No separate Tanya Alam consent type SHALL be added.

#### Scenario: Existing parent after the update
- **WHEN** a parent who consented to the old version opens the app
- **THEN** the app SHALL show the consent screen before the main shell

#### Scenario: Identify with outdated consent
- **WHEN** an account with outdated consent calls identify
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
