## ADDED Requirements
### Requirement: Saran Mingguan Screen
The backoffice SHALL provide "Laporan Orang Tua › Saran mingguan" with feature and status filters, a tips table, and an editor with rule-dependent fields, a placeholder list, a live preview, a block on unknown placeholders and a confirmation that a PAUD teacher reviewed the tip before it goes live.

#### Scenario: Unknown placeholder
- **WHEN** the admin types `{tinggi}` in the text
- **THEN** "Penanda tidak dikenal: {tinggi}" is shown and "Simpan" is blocked

#### Scenario: Publish without the role
- **WHEN** an editor saves a tip as "Aktif" and the API answers 403
- **THEN** the page shows "Hanya publisher yang bisa mengaktifkan saran."

### Requirement: Kesehatan Laporan Screen
The backoffice SHALL provide "Laporan Orang Tua › Kesehatan laporan" with 7/30-day tabs, tiles and tables for events received, late and rejected and for Sunday summaries, warning colours when failed summaries exceed 2% or turned-off summaries exceed 15% of sends, and counts only.

#### Scenario: Many failures
- **WHEN** 3% of the latest Sunday's summaries failed
- **THEN** the "Ringkasan terkirim" tile is shown in the warning colour

### Requirement: Child Report State On User Detail
The user detail page SHALL show a "Laporan anak" card listing each child as "Anak {n}" with last activity and this week's numbers, without names, photos or words.

#### Scenario: Support view
- **WHEN** support opens a user with one active child
- **THEN** "Anak 1" is listed with minutes, active days, objects found and Angka answers
