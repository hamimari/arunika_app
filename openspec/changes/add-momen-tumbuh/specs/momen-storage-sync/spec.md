## ADDED Requirements
### Requirement: Local-First Storage
The app SHALL keep moments, letters and the sync queue in a local SQLite database and media in the app's private documents folder (`momen/{childId}/{momentId}/{n}.jpg` plus a 512 px thumbnail), SHALL write locally first and sync afterwards, and SHALL never upload media to arunika's servers.

#### Scenario: Save offline
- **WHEN** the parent saves a moment with no connection
- **THEN** it appears in the timeline at once and is pushed when the connection returns

### Requirement: Record Sync Between Phones
The app SHALL push changed records encrypted, pull changes from its cursor, merge conflicting edits per field (later edit wins) and show "diubah {author}" when the other phone's edit won, apply remote deletions by removing local files, and run sync on start, on resume, shortly after each write and every 15 minutes while open.

#### Scenario: Two phones edit one moment offline
- **WHEN** Bunda edits the title and Ayah edits the note of the same moment offline and both sync
- **THEN** both phones end with Bunda's title and Ayah's note

#### Scenario: Remote delete
- **WHEN** a moment is deleted on the other phone
- **THEN** after the next pull it is gone from this phone with its local files

### Requirement: Google Drive Backup
A parent SHALL be able to connect Google Drive from the storage screen with consent copy that photos go to the parent's own Google account, not to arunika; the app SHALL create the folder "arunika · Momen keluarga" (one sub-folder per child), upload originals on Wi-Fi only by default ("Cadangkan hanya lewat Wi-Fi"), share the folder with the other parent's Google account when it differs, download a missing local photo from Drive on open, and show the backup status per device ("Tersinkron", "{n} foto menunggu Wi-Fi").

#### Scenario: Mobile data
- **WHEN** Wi-Fi-only is on and the phone is on mobile data
- **THEN** uploads wait and the status says "{n} foto menunggu Wi-Fi"

#### Scenario: Folder deleted by the user
- **WHEN** the Drive folder was deleted in Drive
- **THEN** the next sync recreates it and re-uploads the local media

#### Scenario: Revoked access
- **WHEN** the Drive token is revoked
- **THEN** the storage screen shows that Drive must be reconnected and nothing is lost locally

### Requirement: Storage Screen
"Penyimpanan dan pengaturan Momen" SHALL show the space used on this phone with moment counts per child, the Drive card (connected: account, last backup, folder and shared state; not connected: "Foto hanya ada di HP ini" warning and "Sambungkan Google Drive"), device statuses, the Wi-Fi switch, per-child "Pengingat foto bulanan" and "Cek sebelum dibagikan ke publik" switches and hidden events, the recovery code reminder, "Semua foto dan catatan (ZIP)", "Album PDF tahun pertama {nama}" (one per age year with moments), and "Album Keluarga di arunika · Segera" with "Kabari saya"; it SHALL be reachable from Profil and from the timeline footer.

#### Scenario: Kabari saya
- **WHEN** the parent taps "Kabari saya"
- **THEN** a `kabari_saya` event is queued once and the button reads "Kami akan kabari"

#### Scenario: Backup reminder
- **WHEN** the tenth moment is saved and Drive is not connected
- **THEN** a sheet suggests connecting Google Drive, once

### Requirement: Export
The app SHALL export all moments as a ZIP (media plus a readable `momen.json`) streamed to a temporary file and handed to the share sheet, and a PDF album per year of age that excludes locked moments.

#### Scenario: PDF excludes locked moments
- **WHEN** the first-year PDF is built and one moment is locked
- **THEN** the locked moment is not in the PDF
