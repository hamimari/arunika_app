## ADDED Requirements
### Requirement: R5.1 Sharing behind the gate shows what is shared
The share screen SHALL require the server parent gate and SHALL list what is shared (✓ Gambar peta, ✓ {n} petunjuk, ✓ Rekaman suara when any) and what never is (✕ Foto apa pun, ✕ Alamat, lokasi, ✕ Nama lengkap), with consent text approved by legal before `pp_sharing` is turned on in production.

#### Scenario: Open share
- **WHEN** a parent taps "Ajak teman main" or "Bagikan"
- **THEN** the gate is asked and then the shared / never-shared lists are shown

### Requirement: R5.2 Nickname or "Peta dari teman"
The share screen SHALL offer "Tampilkan nama panggilan "{nickname}"" (default on); when off the guest SHALL see "Peta dari teman" as map name and "teman" as sender, and the nickname SHALL be removed from labels, room names, title and clue texts of the snapshot.

#### Scenario: Nickname hidden
- **WHEN** the switch is off and the map is "Rumah hamiz"
- **THEN** the snapshot map name is "Peta dari teman" and no snapshot string contains "hamiz"

### Requirement: R5.3 Six-digit code, 24 hours, 5 families, owner approval
An active share SHALL have a 6-digit code from a CSPRNG, stored only as a keyed hash, unique among live codes, valid 24 hours (never beyond access end); at most 5 families SHALL be approved; every family that joins by code SHALL need the owner's approval; "Buat kode baru" SHALL replace the code immediately.

#### Scenario: Sixth family
- **WHEN** 5 families are approved and a sixth enters the code
- **THEN** the lookup answers `CODE_INVALID`

#### Scenario: Expired code
- **WHEN** a code is entered 25 hours after it was issued
- **THEN** the lookup answers `CODE_INVALID`

### Requirement: Code brute-force and enumeration protection
Code lookups SHALL need the gate, SHALL be limited to 10 failed attempts per account per hour (then 1 hour lock, 429 `CODE_LOCKED`) and 30 lookups per IP (IPv6: per /64) per hour, SHALL cap wrong codes at 3000 per hour over all accounts, SHALL fail closed when the limiter store is down (503), and SHALL answer one identical 404 `CODE_INVALID` for unknown, expired, revoked, ended, full and declined cases.

#### Scenario: Eleventh wrong code
- **WHEN** an account sends 10 wrong codes within an hour and then an eleventh
- **THEN** the server answers 429 `CODE_LOCKED` with `retry_after_s`, even if the eleventh code is valid

### Requirement: R5.4 Direct send to linked families
After a family was approved once by code, both accounts SHALL be linked (`pp_family_links`, labels only); the owner SHALL be able to send a share directly to a linked family without a code, the guest SHALL accept it behind the gate, and either side SHALL be able to remove the link. Removing it SHALL also end both families' access to each other's shares (the removed guest becomes `declined`, the caller as guest `left`), and the app SHALL delete local copies it may no longer keep.

#### Scenario: Send to Keluarga Nadia
- **WHEN** the owner taps "Kirim" next to "Keluarga Nadia"
- **THEN** Nadia's parent gets a push and the hunt appears under received hunts until accepted

### Requirement: R5.5 Join with preview and permission
The receiving parent SHALL enter the code behind the gate, see a preview (title, sender nickname or "teman", clue count, map name, layers; no map drawing), enter a family label, and ask permission; the owner SHALL get a push and approve or decline; the guest SHALL be able to play only after approval.

#### Scenario: Waiting for approval
- **WHEN** the guest taps "Minta izin ke orang tua hamiz"
- **THEN** the button shows "Menunggu persetujuan…" and the snapshot is not available until approval

### Requirement: R5.6 Access ends after 7 days or on revoke
Guest access SHALL end 7 days after the share became active, or when the owner revokes it ("Cabut"); after the end the snapshot route SHALL answer 410 `SHARE_ENDED`, share voice copies SHALL be deleted, and the guest app SHALL delete its local copy on its next open (also offline, from the stored end time).

#### Scenario: Revoke
- **WHEN** the owner revokes a share
- **THEN** the guest's next snapshot request answers 410 and the guest app deletes the hunt

#### Scenario: Never reviewed
- **WHEN** a share is still `pending_review` 7 days after it was created
- **THEN** it is `ended` with null `access_until`, its voice copies are deleted, and the owner is offered to share again

### Requirement: Unsafe shares are paused
An active share SHALL be paused while its hunt is not ready or a shared pin is no longer safe on the owner's current map. Share objects SHALL carry `paused`; snapshot and play start SHALL answer 410 `SHARE_PAUSED`; the guest app SHALL delete its offline copy, say the hunt is being updated, and fetch it again once `paused` is false.

#### Scenario: Owner edits the hunt
- **WHEN** the owner's hunt is no longer ready and the guest starts to play
- **THEN** the server answers 410 `SHARE_PAUSED` and the guest app deletes the copy and shows "sedang diperbarui"

### Requirement: Names without direction controls
The server SHALL refuse bidi control characters in a share nickname or family label (422 `VALIDATION_FAILED`); the app SHALL remove them before sending and explain a refusal in Indonesian.

#### Scenario: Override character
- **WHEN** a family label contains U+202E
- **THEN** the app sends it without that character

### Requirement: R5.8 No re-share, edit or export of received hunts
Received hunts SHALL be read-only in the app: no edit, share, "Ajak teman main", export or copy actions, and the server SHALL refuse every owner route for a received hunt (404). The local copy SHALL be stored encrypted (AES-GCM, key in secure storage).

#### Scenario: Received hunt end screen
- **WHEN** a guest finishes a received hunt
- **THEN** the end screen shows "Main lagi" but not "Ajak teman main" or "Gantian"

### Requirement: D6 Sharing only inside arunika for playdates
Sharing SHALL work only between arunika accounts by code or direct send with both parents approving; there SHALL be no public link, gallery, chat or messaging, and every sharing route SHALL be disabled while `pp_sharing` is off (403 `FEATURE_DISABLED`).

#### Scenario: Flag off
- **WHEN** `pp_sharing` is off and a share is created
- **THEN** the server answers 403 `FEATURE_DISABLED` and the app hides all sharing entry points

### Requirement: Snapshot contents
A share SHALL send only a frozen snapshot (design.md D-SHARE): map layers without `by` and without colouring strokes, doors, sanitised labels and room names, clue positions, texts and voice references; private name tokens of the owner's children SHALL be removed; owner ids of maps and hunts SHALL NOT appear; voices SHALL be served only by 10-minute signed URLs.

#### Scenario: Full name in a label
- **WHEN** a label reads "Kamar Hamiz Akbar" and the child is "Hamiz Akbar"
- **THEN** the label is not in the snapshot

### Requirement: Shares wait for moderation
A share with any held field SHALL start as `pending_review` without a code, become `active` only when the last hold is decided, and notify the owner; hidden fields SHALL be blanked in the snapshot and the owner told.

#### Scenario: Held phone number
- **WHEN** a clue contains "0812 3456 7890"
- **THEN** the share is `pending_review` and the code button reads "Menunggu pemeriksaan"
