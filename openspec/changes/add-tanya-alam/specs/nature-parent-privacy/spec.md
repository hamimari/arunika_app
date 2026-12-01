## ADDED Requirements

### Requirement: Parent summary
`GET /children/:childId/nature/summary?week=` SHALL return finds, new species and Tanya Alam minutes for the week (camera sessions capped at 10 minutes each), danger events (`no_touch`, `poison_eat`) first, every find with time, place label, facts heard and talk prompt, and refused captures (face, not nature) without images.

#### Scenario: Danger event listed
- **WHEN** a child saw a `no_touch` result this week
- **THEN** the summary SHALL list it in `danger_events`

### Requirement: Danger and weekly notifications
A `no_touch` or `poison_eat` result SHALL push a notification to the account's devices at most once per child per 10 minutes, unless the parent turned it off. A job on Sunday at 16:00 Asia/Jakarta SHALL push a weekly summary to accounts with at least one find that week.

#### Scenario: Two dangers within 10 minutes
- **WHEN** a child gets two `no_touch` results 3 minutes apart
- **THEN** exactly one danger push SHALL be sent

### Requirement: Parent settings and consent
The parent SHALL be able to set: Tanya Alam on/off, store journal photos in the cloud (default off), place labels on/off, call sound on danger on/off, gallery pick on/off, danger push on/off. First use SHALL require parental consent recorded in `user_consents` with document `NATURE_PHOTOS` and a version.

#### Scenario: No consent yet
- **WHEN** a child's account has no `NATURE_PHOTOS` consent
- **THEN** upload and identify SHALL respond 403 `CONSENT_REQUIRED`

### Requirement: Photo retention and deletion
Uploaded photos SHALL be deleted within 24 hours unless saved to the journal with cloud storage on. Provider candidates SHALL be reduced to the chosen species after 90 days. `DELETE /children/:childId/nature/journal/:id` SHALL delete one find; `DELETE /children/:childId/nature/data` SHALL remove every find, identification, photo and reward for the child within 24 hours. Account deletion SHALL include all Tanya Alam data.

#### Scenario: Temp photo expires
- **WHEN** an uploaded photo is not saved for 24 hours
- **THEN** the object SHALL be deleted and `photo_key` SHALL be null

#### Scenario: Delete all
- **WHEN** a parent deletes all Tanya Alam data for a child
- **THEN** within 24 hours no journal row, identification or photo for that child SHALL remain

### Requirement: PDF export
`GET /children/:childId/nature/export.pdf` SHALL return the journal and summary as a PDF, with photos only when cloud storage is on.

#### Scenario: Export without cloud photos
- **WHEN** cloud storage is off
- **THEN** the PDF SHALL list finds without photos
