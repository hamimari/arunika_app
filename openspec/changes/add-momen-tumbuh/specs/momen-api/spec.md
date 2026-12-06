## ADDED Requirements
### Requirement: Momen Device Registry
The backend SHALL register Momen devices per parent account at `POST /momen/devices` with a client-minted id, author label (`bunda|ayah`), device kind (`phone|tablet`) and a 32-byte X25519 public key; the first device of an account without a family key SHALL become `trusted`, later devices `pending`; a trusted device SHALL approve a pending device by uploading the family key wrapped for it; and every `/momen` call except `GET /momen/content` SHALL require the `X-Momen-Device` header naming a registered, non-revoked device of the caller.

#### Scenario: First device
- **WHEN** a parent whose account has no Momen device registers one
- **THEN** the device is `trusted` and the response says `needs_family_key: true`

#### Scenario: Second phone waits for approval
- **WHEN** a second device registers on the same account
- **THEN** it is `pending` and appears in `GET /momen/devices` for the trusted device

#### Scenario: Approval
- **WHEN** a trusted device posts `POST /momen/devices/:id/approve` with a wrapped key for the current key version
- **THEN** the pending device becomes `trusted` and `GET /momen/keys` from it returns that wrapped key

#### Scenario: Revoked device
- **WHEN** a revoked device calls `GET /momen/records`
- **THEN** the backend answers 403 `DEVICE_REVOKED`

#### Scenario: Missing device header
- **WHEN** a call to `/momen/records` has no `X-Momen-Device` header
- **THEN** the backend answers 403 `DEVICE_NOT_REGISTERED`

### Requirement: Wrapped Family Keys and Recovery Copy
The backend SHALL store only wrapped family keys (per device and key version) and one recovery-code-wrapped copy per account and key version, SHALL return to a device only its own wrapped keys, and SHALL never receive or store an unwrapped key.

#### Scenario: Own keys only
- **WHEN** device A calls `GET /momen/keys`
- **THEN** only rows with `device_id = A` are returned

#### Scenario: Recovery copy
- **WHEN** a device of the account calls `GET /momen/recovery`
- **THEN** the backend returns the stored wrapped key and its key version, or 404 `RECOVERY_NOT_SET`

### Requirement: Encrypted Record Sync
The backend SHALL store moment and letter records as ciphertext with only `child_id`, `kind`, `tag`, `source`, `moment_date`, `key_version` and versions in plain form; SHALL upsert at `PUT /momen/records/:id` with optimistic concurrency on `base_version` (409 `VERSION_CONFLICT` with the server copy); SHALL soft delete at `DELETE /momen/records/:id` by emptying the ciphertext; and SHALL serve changes in write order at `GET /momen/records?since=` with a cursor, `has_more`, and `full_resync` when the cursor is older than purged tombstones.

#### Scenario: Create
- **WHEN** a device puts a new record with `base_version: 0` for a child the caller owns
- **THEN** the backend stores it with `version: 1` and returns it with its `change_seq`

#### Scenario: Stale edit
- **WHEN** a device puts a record with `base_version: 2` while the server holds version 3
- **THEN** the backend answers 409 `VERSION_CONFLICT` with the version-3 record

#### Scenario: Another parent's child
- **WHEN** a record names a child the caller does not own
- **THEN** the backend answers 404 `CHILD_NOT_FOUND`

#### Scenario: Pull after delete
- **WHEN** a record was deleted after the device's cursor
- **THEN** the pull returns it with `deleted: true` and no ciphertext

#### Scenario: Cursor older than purge
- **WHEN** a device pulls with a cursor below the purge watermark
- **THEN** the response has `full_resync: true` and starts from cursor 0

### Requirement: Sealed Letter Lock
The backend SHALL store, for a letter record, the open date, the writer's author label and the letter key wrapped with the family key, and SHALL return that wrapped key at `GET /momen/letters/:id/key` to devices whose author label equals the writer's at any time and to other devices of the account only on or after the open date (Asia/Jakarta), answering 423 `LETTER_SEALED` with `open_on` before it.

#### Scenario: Other parent before the date
- **WHEN** an `ayah` device asks for the key of a letter written by `bunda` that opens tomorrow
- **THEN** the backend answers 423 `LETTER_SEALED`

#### Scenario: Open date reached
- **WHEN** the same device asks on the open date
- **THEN** the backend returns the wrapped key

### Requirement: Drive Link, Heartbeat and Settings
The backend SHALL store per account the Drive folder id, owner device, sharing list, status and last backup time (`GET|PUT /momen/drive-link`); per device the last sync result code, pending uploads and Drive state (`POST /momen/heartbeat`, which returns and clears `resync_requested`); and per child `reminders_on`, `public_check_on` and hidden event keys (`GET|PUT /children/:childId/momen/settings`, defaults on, on, none).

#### Scenario: Support asked for a re-sync
- **WHEN** a device posts a heartbeat after support requested a re-sync for it
- **THEN** the response has `resync_requested: true` and the next heartbeat has `false`

#### Scenario: Settings default
- **WHEN** the app reads settings for a child that has none stored
- **THEN** `reminders_on` and `public_check_on` are true and `hidden_events` is empty

### Requirement: Momen Content for the App
`GET /momen/content` SHALL return the live ideas, events, reminders and card themes with an ETag and answer 304 for a matching `If-None-Match`.

#### Scenario: Unchanged content
- **WHEN** the app sends the ETag it cached
- **THEN** the backend answers 304 with no body

### Requirement: Momen Usage Events
`POST /momen/events` SHALL accept up to 100 events per call whose names and props come from a fixed enum list, store them with the account and time, reject unknown names or props per event without failing the batch, and never store free text.

#### Scenario: Unknown prop
- **WHEN** an event `card_shared` carries `{"dest":"instagram","caption":"hi"}`
- **THEN** that event is rejected with reason `invalid_props` and the others are stored

### Requirement: No Media on the Server
No Momen endpoint SHALL accept photo, video or voice data; record bodies SHALL be at most 64 KiB of ciphertext.

#### Scenario: Oversized record
- **WHEN** a record's ciphertext is larger than 64 KiB
- **THEN** the backend answers 413 `RECORD_TOO_LARGE`
