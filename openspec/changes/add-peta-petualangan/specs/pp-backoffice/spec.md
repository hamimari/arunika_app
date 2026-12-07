## ADDED Requirements
### Requirement: Peta Petualangan menu
The backoffice SHALL show a menu group "Peta Petualangan" with "Komponen peta" and "Teka-teki dan template" for admins with `pp_content`, and "Berbagi dan laporan" for admins with `pp_content` or `pp_moderator`; the Berbagi entry SHALL show the open-hold count as a badge for moderators.

#### Scenario: Moderator only
- **WHEN** an admin with only `pp_moderator` logs in
- **THEN** the group shows only "Berbagi dan laporan"

### Requirement: Komponen peta page
The page SHALL show the component grid with group tabs ("Semua (32)", Stiker & hewan, …), each tile with art, size, usage count and a "TIDAK AMAN" badge when unsafe; a detail panel SHALL edit name, group/app tab, layer, size, unsafe, blocking, rotatable, auto-connect, visible, upload SVG with grid preview (shown only through an `<img>` element), show the unsafe-impact count when unsafe is turned on, and offer "Periksa paket" (dry run) and "Terbitkan paket v{n}" with confirmation of unsafe changes.

#### Scenario: Upload rejected
- **WHEN** an uploaded SVG is rejected
- **THEN** the panel shows the reason in Indonesian and keeps the old art

#### Scenario: Unsafe impact
- **WHEN** a content admin switches "Area tidak aman" on for Kulkas
- **THEN** the panel shows "{n} perburuan punya titik di dekat komponen ini" before saving

### Requirement: R6.5 Teka-teki dan template page
The page SHALL have tabs Teka-teki (riddles per component and age range), Template peta (Rumah + halaman, Apartemen, Halaman, Sekolah, with layers, premium flag and a validated map document) and Ide perburuan (ordered component steps, ages, premium), each with a table, editor drawer and status (draft, live, hidden), and SHALL show the safe-area rules text.

#### Scenario: New riddle
- **WHEN** a content admin adds "Aku punya bantal…" for Kasur, ages 3–6
- **THEN** it is saved as draft and listed with status "Perlu suara"

### Requirement: R6.6 Riddles need a recorded voice
A riddle SHALL become live only with a recorded voice attached (uploaded through the existing audio asset upload), enforced by the database and the API (422 `VOICE_REQUIRED`); riddle text SHALL pass the clue filter (422 `RIDDLE_TEXT_FLAGGED`); only live riddles SHALL be offered in the app.

#### Scenario: Publish without voice
- **WHEN** a riddle without voice is set to live
- **THEN** the API answers 422 `VOICE_REQUIRED`

### Requirement: R6.7 Berbagi dan laporan page
The page SHALL show counts only (codes created, families joined, declined percentage, clues auto-held, open holds, maps started, hunts ready, hunts using both layers, plays finished, median minutes, playdate codes played) for a chosen period, and a review queue of holds with the hunt title, time, reason, the held text or a voice player, and actions "Sembunyikan teks" and "Izinkan"; each decision SHALL be audited, and no child photo or child name SHALL be shown.

#### Scenario: Hide a held text
- **WHEN** a moderator taps "Sembunyikan teks" on a held clue
- **THEN** the row shows "✓ Teks disembunyikan" and the owner is notified

#### Scenario: Listen to a held voice
- **WHEN** a moderator opens a `VOICE_UNREVIEWED` hold
- **THEN** the voice plays from a 10-minute admin media URL and the read is audited

### Requirement: Feature role management
The admins page SHALL let a publisher grant or remove `pp_content` and `pp_moderator` per admin.

#### Scenario: Grant moderator
- **WHEN** a publisher ticks `pp_moderator` for an admin
- **THEN** that admin sees "Berbagi dan laporan" after the next page load
