## ADDED Requirements
### Requirement: Word Bank Pack
The backend SHALL serve the live word bank to the app at `GET /bh/pack` with the pack version as ETag, answering 304 when the client already has the current version.

#### Scenario: First download
- **WHEN** a signed-in user calls `GET /bh/pack` without `If-None-Match`
- **THEN** the response lists every `live` word with letter, syllables, english, synonyms, model labels, unsafe flag, picture and audio URLs, plus `version` and `device_threshold`

#### Scenario: Unchanged pack
- **WHEN** the client sends `If-None-Match` equal to the current ETag
- **THEN** the backend answers 304 with no body

#### Scenario: Free user receives no English audio
- **WHEN** a user without Akses Premium downloads the pack
- **THEN** the English audio URLs are omitted

### Requirement: Daily Free Hunt Quota
The backend SHALL allow a child without Akses Premium one counted hunt per Asia/Jakarta day; a hunt counts when its first check is recorded.

#### Scenario: Second hunt on the same day
- **WHEN** a free child that already recorded a check on a hunt today starts another hunt
- **THEN** `POST /children/:childId/bh/hunts` answers 402 with `reason: "quota"` and `resets_at` at the next local midnight

#### Scenario: Crash before the photo
- **WHEN** a free child starts a hunt but never records a check
- **THEN** the quota is not used and the next hunt start succeeds

#### Scenario: Premium child
- **WHEN** a child of a premium parent starts any number of hunts
- **THEN** every hunt starts

### Requirement: Premium Feature Gates
The backend SHALL enforce Akses Premium for levels 2 and 3, bilingual audio, Kamus PDF export and the full parent report, regardless of what the app shows.

#### Scenario: Free child asks for level 2
- **WHEN** a free child starts a hunt with `level: 2`
- **THEN** the backend answers 402 with `reason: "premium"`

#### Scenario: Free user exports the Kamus
- **WHEN** a free user calls `POST /children/:childId/bh/kamus/export`
- **THEN** the backend answers 402 with `reason: "premium"`

### Requirement: Offline Quota Token
The backend SHALL issue a signed quota token per child and day so a free child can play one hunt offline, and SHALL accept it when the offline hunt syncs.

#### Scenario: Sync of an offline hunt
- **WHEN** the app replays `POST /children/:childId/bh/hunts` with a client id and a valid token for the hunt's day
- **THEN** the hunt is created with that id and its checks count against that day's quota

#### Scenario: Forged token
- **WHEN** the token's signature or child does not match
- **THEN** the backend answers 400 `INVALID_QUOTA_TOKEN`

### Requirement: Constrained Server Check
The backend SHALL classify an uploaded photo only among at most 20 candidate words from the bank, SHALL never persist or log the image, and SHALL rate-limit server checks to 3 per minute and 30 per day per child.

#### Scenario: Model answers outside the candidates
- **WHEN** the classifier returns a word that is not among the candidates
- **THEN** the backend answers `{word: null}` (unsure)

#### Scenario: Rate limit
- **WHEN** a child makes a fourth server check within one minute
- **THEN** the backend answers 429 with `reason: "rate_limited"` and the app uses the picker

#### Scenario: No provider configured
- **WHEN** `BH_VISION_PROVIDER` is `none`
- **THEN** the backend answers `{word: null}` without calling any model

### Requirement: Recorded Checks and Reports
The backend SHALL record each finished check with source (`device|server|picker`) and outcome (`right|other_letter|unsafe|failed`), add right and other-letter words to the child's Kamus, update letter mastery, and accept a "bukan itu" report with an optional actual word.

#### Scenario: Right answer
- **WHEN** the app records a `right` check for word "bola" on hunt B
- **THEN** a `bh_checks` row is stored, `bh_kamus(child, bola)` is created or its count incremented, and `bh_letter_stats(child, B)` is recomputed

#### Scenario: Unmatched labels
- **WHEN** a check carries `unmatched_labels: ["bucket"]`
- **THEN** `bh_missing_labels` gains one row per child and day for "bucket"

#### Scenario: Report
- **WHEN** the parent taps "Bukan gelas? Beri tahu kami" and picks "botol"
- **THEN** the check is marked `reported` with `actual_word_id` = botol

### Requirement: Letter Mastery
The backend SHALL compute per child and letter `lancar` when there were at least 3 right checks and 1 built word with no confusion in the last 14 days, `belajar` when there was at least one right check, otherwise `belum`, after each check and in a nightly job.

#### Scenario: Becomes lancar
- **WHEN** a child has 3 right B checks and one level-3 B hunt in the last 14 days and no confusion
- **THEN** the B mastery is `lancar`

### Requirement: Parent Report
The backend SHALL serve a weekly report per child with objects found, letters recognised, words built, mastery per letter, confusions and a next-week suggestion; free users get totals only.

#### Scenario: Premium report
- **WHEN** a premium parent calls `GET /children/:childId/bh/report?week=2026-W47`
- **THEN** the response has totals, `letters` mastery, per-letter detail and `suggestion`

#### Scenario: Free report
- **WHEN** a free parent calls the same endpoint
- **THEN** only the totals are returned with `full: false`

### Requirement: Kamus Metadata Sync
The backend SHALL store Kamus metadata (word, letter, first date, count) and never photos, and SHALL merge entries the app saved offline.

#### Scenario: Offline entries
- **WHEN** the app sends `PUT /children/:childId/bh/kamus` with entries saved offline
- **THEN** each entry is upserted keeping the earliest `first_at` and the higher count
