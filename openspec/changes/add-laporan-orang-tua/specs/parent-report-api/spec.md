## ADDED Requirements
### Requirement: Play Session Events
The backend SHALL accept app-reported play sessions at `POST /children/:childId/play-events` for a child owned by the caller, store only id, child, device id, device kind (`phone|tablet`), feature (`huruf|berburu_huruf|angka|dongeng|kartu_ar`), kind `session`, start time, duration (1–3600 s) and the Asia/Jakarta local day, upsert on the event id, and report accepted, duplicate and rejected events without failing the batch.

#### Scenario: Retry of a batch
- **WHEN** the app posts the same batch of events twice
- **THEN** the second response lists every event as a duplicate and the weekly minutes do not change

#### Scenario: Invalid event in a batch
- **WHEN** a batch contains one event with `duration_s: 0`
- **THEN** the response is 200, that event is rejected with reason `invalid_duration` and the others are accepted

#### Scenario: Another parent's child
- **WHEN** a parent posts events for a child they do not own
- **THEN** the backend answers 404 `CHILD_NOT_FOUND`

### Requirement: Report Week
Every report endpoint SHALL take `week=YYYY-Www` (ISO week, Monday 00.00 to the next Monday 00.00 Asia/Jakarta), default to the current week, accept only the current week and the 11 before it, and answer 400 `INVALID_WEEK` otherwise; responses SHALL include `prev_week` and `next_week` (null at the edges).

#### Scenario: Future week
- **WHEN** a parent asks for next week
- **THEN** the backend answers 400 `INVALID_WEEK`

### Requirement: Weekly Learning Report
`GET /children/:childId/report?week=` SHALL return, for the owner of the child, the weekly card (minutes as the sum of per-device minutes, minutes of the previous week or null, the date minute counting started, active days out of 7, objects found, devices with minutes, favourite feature) and one card per feature used in the 28 days before the week ends, in the order Huruf, Angka, each with whether it was played this week, its headline numbers and one tip.

#### Scenario: Minutes per device
- **WHEN** a child played 16 minutes on a phone and 26 minutes on a tablet in the week
- **THEN** `weekly.minutes` is 42 and `weekly.devices` lists the tablet (26) then the phone (16)

#### Scenario: Feature not played this week
- **WHEN** a child used Angka 20 days ago but not this week
- **THEN** the Angka card is returned with `played_this_week: false`

#### Scenario: Feature never used
- **WHEN** a child never used Huruf
- **THEN** no Huruf card is returned

### Requirement: Huruf Detail Report
`GET /children/:childId/report/huruf?week=` SHALL return the week's totals (objects found, first letters recognised, words built, excluding checks reported "bukan itu") and, for Akses Premium, the 26-letter mastery grid over the 14 days ending at the earlier of now and the week's end (state `strong` for at least 3 right checks and 1 built word with no confusion, `nearly` for at least 1 right check, otherwise `practice`, with words, attempts and confusions per letter), the four PAUD goals and next week's tip.

#### Scenario: Letter becomes strong
- **WHEN** a child has 3 right B checks, one of them built, and no confusion in the window
- **THEN** B has state `strong`

### Requirement: Angka Detail Report
`GET /children/:childId/report/angka?week=` SHALL return the header (current age group, level, range, levels done and total, stars and maximum stars, days played in the week) and, for Akses Premium, first-try accuracy per count in the current range over the 14-day window with state `strong` (≥ 85%), `nearly` (60–84%) or `practice` (< 60%), up to 3 weak counts, accuracy per answer method, the 10 digits 0–9 with whether each was traced, and a "Coba di rumah" tip.

#### Scenario: Digit never traced
- **WHEN** a premium child traced 1, 2, 3 and 7
- **THEN** `digits` has 10 entries and only 1, 2, 3 and 7 are `done: true`

### Requirement: Premium Cut On The Server
For a parent without an active Akses Premium subscription the backend SHALL omit the Premium keys from the JSON (Huruf: `window`, `mastery`, `goals`, `tip`; Angka: `per_count`, `weak_counts`, `per_method`, `digits`, `tip`), SHALL send feature cards with `tip: null` and `tip_locked: true`, and SHALL apply the same cut to the existing `GET /children/:childId/angka/report` (empty lists and `full: false`); a lapsed subscription SHALL fall back to the free view without deleting anything.

#### Scenario: Free Huruf detail
- **WHEN** a free parent calls `GET /children/:childId/report/huruf`
- **THEN** the response has `totals` and `tip_locked: true` and no `mastery`, `goals` or `tip` key

#### Scenario: Old Angka report for a free parent
- **WHEN** a free parent calls `GET /children/:childId/angka/report`
- **THEN** `per_count`, `per_mode` and `tracing_done` are empty and `full` is false

### Requirement: Numbers Agree Everywhere
The weekly card, the feature cards, the detail pages, the Berburu Huruf report endpoint and the weekly summary SHALL compute the same number from the same helper, so for one child and week they are identical.

#### Scenario: Seeded week
- **WHEN** a week of events is seeded and every report endpoint and the summary text are read
- **THEN** objects found, minutes and strong letters are equal wherever they appear

#### Scenario: Late events
- **WHEN** events from three days ago arrive after the report was first read
- **THEN** the next read of that week includes them and equals the result of in-order delivery

### Requirement: Rule-Based Tips
Tips SHALL be chosen on the server from `live` rows of `report_tips` by rule (Huruf confusion pair, Huruf next letter, Angka age group, general fallback), preferring specific rows, rotating ties by ISO week number, falling back to a general tip and then to a built-in default, and SHALL be rendered only with whitelisted placeholders; no tip text is ever generated.

#### Scenario: Confusion tip
- **WHEN** a premium child most often confused B with D in the window
- **THEN** the Huruf tip is a live `huruf_confusion` tip rendered with `{huruf}` = B and `{tertukar}` = D

### Requirement: Play Event Retention
The backend SHALL delete `play_events` rows received more than 120 days ago, daily.

#### Scenario: Old events
- **WHEN** the purge runs
- **THEN** no `play_events` row older than 120 days remains
