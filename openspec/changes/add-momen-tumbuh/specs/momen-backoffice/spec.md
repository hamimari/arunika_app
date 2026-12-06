## ADDED Requirements
### Requirement: Konten dan Pengingat Page
The backoffice SHALL provide "Momen Tumbuh › Konten dan pengingat" with tabs Ide momen per usia, Acara dan tradisi, Pengingat and Tema kartu (each with its count), a table with the design's columns and a status tag, search and filters, and an editor drawer with the type's fields, a live preview of how the item looks in the app, "Simpan dan terbitkan" and "Nonaktifkan" for publishers and "Simpan draf" for everyone, plus the note "Backoffice tidak punya akses ke foto, catatan, atau surat keluarga. Yang dikelola di sini hanya konten bawaan aplikasi."

#### Scenario: Reminder preview
- **WHEN** an admin edits the monthly reminder text "{nama} genap {n} bulan hari ini!"
- **THEN** the preview shows "Nara genap 5 bulan hari ini!"

#### Scenario: Editor role
- **WHEN** an editor opens the drawer
- **THEN** "Simpan dan terbitkan" and "Nonaktifkan" are disabled with the hint that a publisher must publish

### Requirement: Pemakaian dan Dukungan Page
The backoffice SHALL provide "Momen Tumbuh › Pemakaian dan dukungan" with the 30-day KPI tiles, the moment-source breakdown, the "Kabari saya" count, and an account lookup (user id or email) that shows the Momen state card with "Minta HP {label} sinkron ulang" per device and "Kirim panduan sambung Drive"; it SHALL never show titles, notes, photos, voice or letters.

#### Scenario: Lookup
- **WHEN** support searches an email that matches one account
- **THEN** the page shows its moment counts per child ("Anak 1"), sealed letters, Drive status and device statuses

### Requirement: Momen Card on User Detail
The user detail page SHALL show a "Momen" card with the same counts-only state and actions.

#### Scenario: Account without Momen
- **WHEN** the account has no Momen device
- **THEN** the card says "Belum memakai Momen"
