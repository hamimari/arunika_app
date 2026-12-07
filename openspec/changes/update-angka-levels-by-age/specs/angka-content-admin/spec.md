## REMOVED Requirements

### Requirement: Stage settings
**Reason:** Stages are removed; age groups are fixed (3, 4, 5, 6+).
**Migration:** `V73` drops `angka_stages`; `/admin/angka/stages` is removed.

## MODIFIED Requirements

### Requirement: Level fields and validation (v1.1)
A level SHALL carry `age`, `answer_mode`, `layout`, `distractors`, `review`, `easy_first`, `weak_weighting` and `max_wrong_tries`. Content without `age` SHALL be read from its legacy `stage` (1→3, 2→4, 3→5, 4→6). On save, the server SHALL fill `review.min … review.max` as `1 … range.min − 1`. Publishing SHALL enforce `age` from 3 to 6 and the layout limits:
- `dice` up to 6;
- `row` and `circle` up to 10;
- `scatter` up to 15;
- `two_rows` and `ten_frame` up to 20.

It SHALL also enforce:
- the distractor rules (`mixed` only; 1–5; distractor objects published and not counted objects; total up to 20);
- review only when `range.min` is above 1, with fewer review questions than total questions;
- `pick3` up to 19;
- `max_wrong_tries` from 1 to 5.

New levels SHALL default to the stars 10/8 for `pick3` or 9/7 for `pad`.

#### Scenario: Dice too large
- **WHEN** a publisher publishes a `dice` level over 1–8
- **THEN** the server answers 422 with `layout` → `LAYOUT_RANGE`

#### Scenario: Distractors without mixed
- **WHEN** distractors are enabled on a `row` level
- **THEN** publish answers 422 with `distractors.enabled` → `LAYOUT_ONLY_MIXED`

#### Scenario: Age out of range
- **WHEN** a publisher publishes a level with `age: 2`
- **THEN** the server answers 422 with `age` → `OUT_OF_RANGE`

### Requirement: Level accuracy in the list
`GET /admin/angka/levels` SHALL include each level's first-try accuracy over the last 14 days, or null with fewer than 20 answers, and its draft age, range, answer mode, layout, distractor range, review count, `is_free`, and `changes` against the previous row.

#### Scenario: Not enough data
- **WHEN** a level has 12 answers in 14 days
- **THEN** its accuracy is null

## ADDED Requirements

### Requirement: Per-level free toggle
`angka_levels` SHALL have `is_free` (default false), outside the versioned content. A publisher SHALL set it with `POST /admin/angka/levels/:id/set-free` and clear it with `/unset-free`, each recorded in the audit log; an editor SHALL get 403. Any number of levels MAY be free. The change SHALL apply to the app without republishing the level.

#### Scenario: Make a level free
- **WHEN** a publisher sets Level 7 free
- **THEN** the next manifest shows Level 7 with `is_free: true` for every child, and a non-subscriber can start it once it is playable

#### Scenario: Editor can't toggle
- **WHEN** an editor posts set-free
- **THEN** the server answers 403
