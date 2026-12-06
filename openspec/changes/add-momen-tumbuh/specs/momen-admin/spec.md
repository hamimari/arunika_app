## ADDED Requirements
### Requirement: Momen Content Administration
The admin API SHALL list, create and update Momen content items of types `idea`, `event`, `reminder` and `theme` with a validated payload per type, SHALL require the publisher role to publish (`live`) or deactivate (`inactive`) an item, and SHALL audit every change.

#### Scenario: Editor saves a draft
- **WHEN** an editor creates an idea with a valid payload
- **THEN** it is stored as `draft` and does not appear in `GET /momen/content`

#### Scenario: Editor tries to publish
- **WHEN** an editor calls publish on an item
- **THEN** the API answers 403 `PUBLISHER_REQUIRED`

#### Scenario: Unknown placeholder
- **WHEN** a reminder text contains `{alamat}`
- **THEN** the API answers 422 `VALIDATION_FAILED` with field `text`

### Requirement: Momen Usage Counts
`GET /admin/momen/usage?days=30|7` SHALL return counts only: active accounts, moments per active account per month, monthly photos on time, accounts with Drive connected, cards shared, moment sources and "Kabari saya" taps.

#### Scenario: No content in the response
- **WHEN** an admin opens the usage counts
- **THEN** the response contains numbers and enum keys only, no titles, notes, names or ids of children

### Requirement: Momen Support View
`GET /admin/users/:id/momen-state` SHALL return per child (numbered, unnamed) the moment count, the sealed letter count, Drive status and owner label, and per device the author label, kind, status, last sync time, consecutive sync failures, last error code and pending uploads; `POST /admin/users/:id/momen/resync` SHALL flag one device for a full re-sync and `POST /admin/users/:id/momen/drive-guide` SHALL send the Drive setup push at most once per 24 hours.

#### Scenario: Re-sync
- **WHEN** support requests a re-sync of the Ayah phone
- **THEN** that device's next heartbeat returns `resync_requested: true` and the action is in the audit log

#### Scenario: Guide twice
- **WHEN** support sends the Drive guide twice within an hour
- **THEN** the second call answers 409 `ALREADY_SENT`
