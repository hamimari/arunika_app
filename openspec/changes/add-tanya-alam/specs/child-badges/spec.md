## ADDED Requirements

### Requirement: Legacy badges removed
The legacy badge system SHALL be removed: tables `badges` and `user_badges`, `GET /badges`, `/admin/content/badges`, and badge awarding in tracing and counting progress. Tracing and counting progress SHALL keep working without it.

#### Scenario: Old endpoint gone
- **WHEN** a client calls `GET /badges`
- **THEN** the response SHALL be 404

#### Scenario: Tracing still saves
- **WHEN** a tracing attempt is saved
- **THEN** it SHALL be stored without any badge check

### Requirement: Badge definitions with rules
The system SHALL store badges with a unique code, feature, title, description, image URL, a typed rule, sort order and an active flag. Rule types SHALL include `nature_group_count` (`{group, count}`) and `nature_card_finds` (`{count}`). An unknown rule type SHALL be rejected on save.

#### Scenario: Unknown rule type
- **WHEN** a badge is saved with rule type `huruf_letters`
- **THEN** the save SHALL be rejected

### Requirement: Badges earned per child once
`child_badges(child_id, badge_id, earned_at)` SHALL hold earned badges with one row per child and badge. Evaluation SHALL run inside the transaction that changes the counted data and SHALL return only badges newly earned.

#### Scenario: Tenth insect
- **WHEN** a child saves their 10th distinct insect and the Serangga badge requires 10
- **THEN** the save response SHALL list the Serangga badge once and a later save SHALL not list it again

#### Scenario: Inactive badge
- **WHEN** a badge is inactive
- **THEN** it SHALL not be awarded

### Requirement: Badges managed in the backoffice
The backoffice SHALL list, create and edit badges (reviewer or above) and activate or deactivate them (approver or admin).

#### Scenario: Reviewer cannot activate
- **WHEN** a reviewer activates a badge
- **THEN** the response SHALL be 403
