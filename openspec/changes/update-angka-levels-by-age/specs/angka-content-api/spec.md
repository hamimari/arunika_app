## REMOVED Requirements

### Requirement: Angka settings endpoint
**Reason:** Pengaturan Angka is removed for now; the starting age comes from the child's age.
**Migration:** The endpoints are removed. `angka_child_settings` is kept but not read.

## MODIFIED Requirements

### Requirement: Per-child manifest
`GET /learn/angka/manifest` SHALL accept an optional `child_id` owned by the caller. It SHALL return:
- `age_groups`, each with `age`, `level_count` and `range_max`, for the groups that have visible levels;
- `start_age` and `start_level_id`;
- each level's `age`, `answer_mode`, `layout`, `range`, `distractors`, `is_free`, `locked`, `prerequisite_id` and `changes`;
- each number's tracing availability.

`changes` SHALL list what differs from the previous visible level as `{field, from, to}` entries for `range`, `layout`, `answer_mode` and `distractors`, and be empty for the first level. Without `child_id`, it SHALL use age 3 and no progress. A level SHALL be free exactly when its `is_free` is true, and `locked` when it isn't free and the caller has no Akses Premium. The manifest SHALL NOT contain `stages`, `start_stage`, `recommended_stage` or `tracing_enabled`.

#### Scenario: Free follows the toggle
- **WHEN** a non-subscriber's child starts at age 5, and only Level 1 and Level 7 are marked free
- **THEN** exactly Level 1 and Level 7 have `is_free: true`, and every other level is `locked`

#### Scenario: What's new
- **WHEN** Level 4 is `dice` and Level 3 is `row`, with the same range and answer method
- **THEN** Level 4's `changes` is `[{field: "layout", from: "row", to: "dice"}]`

### Requirement: Angka parent report
`GET /children/:id/angka/report` SHALL return:
- the current age group (`age`), the current level's number (`level`) and the group's count `range`, with levels done and total, and stars earned and possible in that group;
- the days played in the last 7 days;
- for each count in the group's ranges, the attempts and first-try percentage over 14 days;
- the first-try percentage per answer method, with the level numbers that use it;
- the digits marked done in Tebalkan.

#### Scenario: Report for the age-4 group
- **WHEN** the child is in the age-4 group with 2 of 4 levels done and 5 stars
- **THEN** the report returns `age: 4`, `2/4` levels, `5/12` stars, and rows for counts 1–5
