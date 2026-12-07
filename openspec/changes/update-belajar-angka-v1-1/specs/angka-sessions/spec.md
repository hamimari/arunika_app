## ADDED Requirements

### Requirement: Stage-ordered unlocking
Levels SHALL be ordered by their published stage and then `sort_order`. A visible, accessible level SHALL be playable for a child when any of these holds:
- its stage is before the child's starting stage;
- it is the first visible level of the starting stage;
- the previous visible level is completed by the child.

Otherwise, starting a session SHALL answer `409 LEVEL_LOCKED`. Explicit `prerequisite_id` values SHALL be ignored.

#### Scenario: Skipped stage stays open
- **WHEN** a child starts at Tahap 2
- **THEN** both Tahap 1 levels and Level 3 are playable, and Level 4 needs Level 3 completed

#### Scenario: Next stage locked
- **WHEN** a child starting at Tahap 2 hasn't completed Level 6
- **THEN** starting Level 7 answers 409 `LEVEL_LOCKED`

### Requirement: Starting stage
The child's starting stage SHALL be the parent's setting when set, or else derived from the child's age: under 4 → 1, 4 → 2, 5 → 3, 6 or more → 4, and no date of birth → 1.

#### Scenario: Age-derived stage
- **WHEN** a 4-year-old has no stage set
- **THEN** the starting stage is 2 and the recommended stage is 2

#### Scenario: Parent override
- **WHEN** the parent saves Tahap 3 for that child
- **THEN** the starting stage is 3, and earlier stars are kept

### Requirement: Reveal after the last wrong try
A question SHALL be finished when it has a correct try, or when it has `max_wrong_tries` wrong tries and that limit is above 0. After that, further tries SHALL be rejected with `422 INVALID_TRY`, and `complete` SHALL accept the session.

#### Scenario: Second wrong answer
- **WHEN** a level has `max_wrong_tries = 2` and the child answers 5 then 3 for a count of 4
- **THEN** the question is finished, not first-try correct, and a third try is rejected

### Requirement: Question results
When a question's first try is recorded, the server SHALL store one result row with the child, level, count, answer mode, whether the first try was right, whether it was a review question, and the time. A session start SHALL snapshot the child's weak counts: up to 3 counts in the level's range with at least 2 results in the last 14 days and first-try accuracy below 85%, sorted by accuracy ascending.

#### Scenario: Weak counts snapshot
- **WHEN** the child got count 5 right first in 1 of 4 tries and count 4 right first in 2 of 3 over the last 14 days
- **THEN** a new 1–5 session snapshots weak counts [5, 4]

### Requirement: Stage completion
`complete` SHALL return `stage_completed: n` the first time a child completes the last visible level of stage n while stage n+1 has a visible level. Otherwise it SHALL return null.

#### Scenario: Finishing Tahap 2
- **WHEN** the child completes Level 6 for the first time
- **THEN** the result has `stage_completed: 2`, and `unlocked_level_ids` contains Level 7
