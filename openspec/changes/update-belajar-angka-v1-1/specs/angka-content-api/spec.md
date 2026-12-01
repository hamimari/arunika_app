## ADDED Requirements

### Requirement: Per-child manifest
`GET /learn/angka/manifest` SHALL accept an optional `child_id` owned by the caller. It SHALL return:
- the stages, each with `no`, `name`, `range`, `age_from` and `age_to`;
- `start_stage` and `tracing_enabled`;
- each level's `stage`, `answer_mode`, `layout`, `free` and `playable`;
- each number's tracing availability.

Without `child_id`, it SHALL use stage 1 and no progress. A level SHALL be free when it is the first visible level of the starting stage.

#### Scenario: Free level follows the stage
- **WHEN** a non-subscriber's child starts at Tahap 2
- **THEN** Level 3 is free and unlocked, and every other level is locked

### Requirement: Angka settings endpoint
`GET /children/:id/angka/settings` SHALL return `start_stage`, `recommended_stage`, `start_stage_set` and `tracing_enabled` (null when not chosen). `PUT` SHALL accept `start_stage` (1–4) and `tracing_enabled` (boolean or null), and answer 404 for a child the caller doesn't own.

#### Scenario: Save settings
- **WHEN** the parent PUTs `{start_stage: 3, tracing_enabled: true}`
- **THEN** a later GET returns them, with `start_stage_set: true`

### Requirement: Angka parent report
`GET /children/:id/angka/report` SHALL return:
- the current stage, with levels done and total, and stars earned and possible in that stage;
- the days played in the last 7 days;
- for each count in the stage's range, the attempts and first-try percentage over 14 days;
- the first-try percentage per answer method, with the level numbers that use it;
- the digits marked done in Tebalkan.

#### Scenario: Report for Tahap 2
- **WHEN** the child is in Tahap 2 with 2 of 4 levels done and 5 stars
- **THEN** the report returns stage 2, `2/4` levels, `5/12` stars, and rows for counts 1–5

### Requirement: Number tracing content
`GET /learn/angka/numbers/:value` SHALL include `tebalkan` for 0–9 when it is enabled: the strokes, tolerance, `mirror_ok`, `enforce_direction`, `min_age` and the feedback texts. For 10, it SHALL return the parts for 1 and then 0. `POST /children/:id/angka/tracing/:digit/complete` SHALL record the digit as done when the digit's number is accessible to the caller, and answer 402 otherwise.

#### Scenario: Free user traces 7
- **WHEN** a non-subscriber posts tracing complete for 7
- **THEN** the server answers 402 `PREMIUM_REQUIRED`
