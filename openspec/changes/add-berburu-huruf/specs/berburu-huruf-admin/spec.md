## ADDED Requirements
### Requirement: Word Bank Administration
The admin API SHALL let admins list, create, update and CSV-import Berburu Huruf words, and SHALL only allow a word to become `live` when it has syllables, model labels and word audio (unsafe words need no audio).

#### Scenario: Live word without audio
- **WHEN** an admin sets `status: live` on a safe word without word audio
- **THEN** the API answers 422 `VALIDATION_FAILED` with field `audio.word`

#### Scenario: Pack version bump
- **WHEN** a live word is updated
- **THEN** the pack version increases and the word's `pack_version` equals it

#### Scenario: CSV import
- **WHEN** an admin uploads a CSV with header `letter,word,syllables,english,synonyms,model_labels,min_age,rare_letter,unsafe`
- **THEN** new words are created as `draft`, existing words (same `word`) are updated, and the response lists created, updated and rejected rows

#### Scenario: Publishing needs the publisher role
- **WHEN** an editor sets a word's status to `live`
- **THEN** the API answers 403

### Requirement: Recognition Quality
The admin API SHALL report, for the last 7, 30 or 90 days, the number of checks, the share finished on device, the "bukan itu" report rate, server checks per 1,000 checks, the most misrecognised word pairs and the labels searched for but missing from the bank, counting children only.

#### Scenario: Quality summary
- **WHEN** an admin calls `GET /admin/bh/quality?days=7`
- **THEN** the response has `checks`, `device_share`, `report_rate`, `server_checks`, `confusions[]` and `missing[]` with child counts, and no photo or child identifier
