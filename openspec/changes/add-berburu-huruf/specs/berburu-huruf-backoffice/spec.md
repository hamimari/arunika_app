## ADDED Requirements
### Requirement: Bank Kata Screen
The backoffice SHALL provide "Berburu Huruf › Bank kata" with an A–Z filter, a word table (Kata, Suku kata, English, Label pengenalan, Status), a side editor for the selected word, "Impor CSV" and "+ Kata baru".

#### Scenario: Filter by letter
- **WHEN** the admin clicks "B"
- **THEN** only words of letter B are listed

#### Scenario: Status chips
- **WHEN** a word is live it shows "Aktif"; when a safe word has no word audio it shows "Perlu suara"; when unsafe it shows "Tidak aman"

#### Scenario: Edit a word
- **WHEN** the admin changes "Suku kata" and saves
- **THEN** the word is updated and the table refreshes

### Requirement: Mutu Pengenalan Screen
The backoffice SHALL provide "Berburu Huruf › Mutu pengenalan" with 7/30/90-day tabs, tiles for checks, device share (target ≥ 75%), report rate (limit 3%) and server cost, the misrecognised words table with actions, the missing words list with "Tambah ke bank", and the checking rules text.

#### Scenario: Add a missing word
- **WHEN** the admin clicks "Tambah ke bank" for "ember · label bucket"
- **THEN** the Bank kata editor opens for a new word prefilled with word "ember" and label "bucket"

#### Scenario: Report rate above limit
- **WHEN** the report rate is above 3%
- **THEN** the tile is shown in the warning colour
