## ADDED Requirements
### Requirement: No location, address or photos in maps
Maps SHALL be drawings only: the document schema SHALL have no image, URL, GPS or address field, the feature SHALL NOT request camera or location permissions, and the server SHALL reject any unknown field.

#### Scenario: Location field sent
- **WHEN** a client sends a document with `"lat": -6.2`
- **THEN** the server answers 422 `DOC_INVALID`

### Requirement: Names only as chosen nickname
Map documents SHALL store no person names except text the family types in labels and room names; shares SHALL strip the children's full-name tokens and, when chosen, the nickname (design.md D-SHARE).

#### Scenario: Share without nickname
- **WHEN** a parent shares with the nickname switch off
- **THEN** the guest sees "Peta dari teman" and "dari teman"

### Requirement: Voice recordings stay private
Voice clues SHALL be stored only on the family's devices and in a private bucket, served only by 10-minute signed URLs, copied into a share only for its lifetime, never recorded from a child (role-swap disables recording), and deleted with the clue, hunt, map or account. A server file deletion that fails SHALL be retried until it succeeds.

#### Scenario: Hunt deleted
- **WHEN** a hunt with two voice clues is deleted
- **THEN** both voice objects are queued and removed by the deletion job

### Requirement: Physical safety by design
Unsafe components and rooms SHALL block pins, the checklist SHALL require an adult outside when the hunt goes to the yard, door banners SHALL say "bersama Ayah atau Ibu", every clue SHALL be confirmed by a parent, and library riddles SHALL pass the unsafe-place filter.

#### Scenario: Riddle mentions stairs
- **WHEN** a content admin saves a riddle containing "tangga"
- **THEN** the save is refused with `RIDDLE_TEXT_FLAGGED`

### Requirement: No personal data in logs
Server logs SHALL NOT contain map documents, labels, room names, clue texts, transcripts, share codes, tokens, nicknames or family labels.

#### Scenario: Join logged
- **WHEN** a guest joins with code 482913 and label "Keluarga Nadia"
- **THEN** neither string appears in the server log output

### Requirement: Received hunts protected on the guest phone
Received snapshots and their voice files SHALL be stored encrypted (AES-GCM with a key in secure storage) and deleted when access ends, when the server answers 404/410 (including `SHARE_PAUSED`), and on account deletion or logout.

#### Scenario: Another account signs in
- **WHEN** a different account signs in on the phone
- **THEN** none of the previous account's maps, recordings, received hunts or queued play calls is shown or sent, and they are removed; while the account is not yet known nothing local is shown

#### Scenario: Expired while offline
- **WHEN** the stored access end has passed and the phone is offline
- **THEN** the app deletes the received hunt on open

### Requirement: Family data left out of Android backups
The app SHALL disable Android backup and SHALL exclude `pp.db` and the recordings folder from cloud backup and device transfer.

#### Scenario: New phone
- **WHEN** Android copies app data to a new phone
- **THEN** maps and recordings are not copied
