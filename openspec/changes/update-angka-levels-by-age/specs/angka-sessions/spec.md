## REMOVED Requirements

### Requirement: Stage-ordered unlocking
**Reason:** Stages are replaced by recommended ages, and paid levels no longer block a non-subscriber's chain.
**Migration:** See "Age-ordered unlocking".

### Requirement: Starting stage
**Reason:** Replaced by a starting age.
**Migration:** stored `start_stage` values are ignored. See "Starting age".

### Requirement: Stage completion
**Reason:** Replaced by age group completion.
**Migration:** `stage_completed` becomes `age_group_completed`. See "Age group completion".

## ADDED Requirements

### Requirement: Age-ordered unlocking
Levels SHALL be ordered by their published `age` and then `sort_order`. The child's chain SHALL be those ordered levels the caller can access (free, or the caller has Akses Premium). A visible, accessible level SHALL be playable when any of these holds:
- its age is below the child's starting group;
- it is the child's starting level;
- the previous level in the chain is completed by the child.

Otherwise, starting a session SHALL answer `409 LEVEL_LOCKED`, or `402 PREMIUM_REQUIRED` when the level isn't accessible.

#### Scenario: Younger levels stay open
- **WHEN** a child starts at age 4 and has Akses Premium
- **THEN** both age-3 levels and Level 3 are playable, and Level 4 needs Level 3 completed

#### Scenario: Paid level skipped for a non-subscriber
- **WHEN** a non-subscriber starting at age 3 completed Level 1, Level 2 is paid and Level 3 is free
- **THEN** Level 3 is playable, and starting Level 2 answers 402

### Requirement: Starting age
The child's starting age SHALL be the child's age clamped to 3–6, and 3 with no date of birth; stored parent settings SHALL be ignored. The starting level SHALL be the first visible level of that age group; when that group has none, the first level of the nearest later group with levels, else of the nearest earlier one.

#### Scenario: Age-derived start
- **WHEN** a 5-year-old has no starting age set
- **THEN** the starting age is 5 and the starting level is the first age-5 level

#### Scenario: Older than six
- **WHEN** an 8-year-old opens Belajar Angka
- **THEN** the starting age is 6

### Requirement: Age group completion
`complete` SHALL return `age_group_completed: a` the first time a child completes the last level of age group `a` in their chain while a later group has a visible level. Otherwise it SHALL return null.

#### Scenario: Finishing the age-4 levels
- **WHEN** the child completes the last age-4 level for the first time
- **THEN** the result has `age_group_completed: 4`, and `unlocked_level_ids` contains the first age-5 level
