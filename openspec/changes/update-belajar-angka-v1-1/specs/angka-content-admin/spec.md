## ADDED Requirements

### Requirement: Stage settings
`GET /admin/angka/stages` SHALL list the 4 stages. A publisher SHALL be able to `PUT /admin/angka/stages/:no` with name (1–30 characters), range (1–20, min ≤ max) and ages (2–8, from ≤ to), recorded in the audit log.

#### Scenario: Rename a stage
- **WHEN** a publisher renames Tahap 1 to "Sampai tiga"
- **THEN** the manifest shows the new name, and an editor's PUT answers 403

### Requirement: Level fields and validation (v1.1)
A level SHALL carry `stage`, `answer_mode`, `layout`, `distractors`, `review`, `easy_first`, `weak_weighting` and `max_wrong_tries`. On save, the server SHALL fill `review.min … review.max` as `1 … stage.range_min − 1`. Publishing SHALL enforce the layout limits:
- `dice` up to 6;
- `row` and `circle` up to 10;
- `scatter` up to 15;
- `two_rows` and `ten_frame` up to 20.

It SHALL also enforce:
- the distractor rules (`mixed` only; 1–5; distractor objects published and not counted objects; total up to 20);
- review only from Tahap 3, with fewer review questions than total questions;
- `pick3` up to 19;
- `max_wrong_tries` from 1 to 5.

New levels SHALL default to the stars 10/8 for `pick3` or 9/7 for `pad`. The per-level free toggles SHALL be removed.

#### Scenario: Dice too large
- **WHEN** a publisher publishes a `dice` level over 1–8
- **THEN** the server answers 422 with `layout` → `LAYOUT_RANGE`

#### Scenario: Distractors without mixed
- **WHEN** distractors are enabled on a `row` level
- **THEN** publish answers 422 with `distractors.enabled` → `LAYOUT_ONLY_MIXED`

### Requirement: Level accuracy in the list
`GET /admin/angka/levels` SHALL include each level's first-try accuracy over the last 14 days, or null with fewer than 20 answers, and its draft stage, answer mode, layout, distractor range and review count.

#### Scenario: Not enough data
- **WHEN** a level has 12 answers in 14 days
- **THEN** its accuracy is null

### Requirement: Number 0 and tracing settings
Numbers SHALL range from 0 to 20, with 0 seeded as "nol", not free. A number's content SHALL include `tebalkan`. Publishing with tracing enabled SHALL require:
- the value is 0–9;
- 1–6 ordered strokes with valid paths on the 300 grid;
- `tolerance` is one of `loose`, `medium` or `strict`;
- `min_age` is 2–7;
- the feedback texts are present.

#### Scenario: Tracing on number 12
- **WHEN** a publisher enables tracing on 12 and publishes
- **THEN** the server answers 422 with `tebalkan.enabled` → `DIGITS_ONLY`
