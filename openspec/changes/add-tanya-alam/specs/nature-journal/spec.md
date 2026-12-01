## ADDED Requirements

### Requirement: Idempotent journal save
`POST /children/:childId/nature/journal` with `{client_id, identification_id, species_id, place_label?, photo_key?}` SHALL upsert one entry per `(child, species)`: the first save sets `first_found_at`; later saves bump `times_found`, `last_found_at` and replace the photo. A repeat with the same `client_id` SHALL return the same result without changing counts.

#### Scenario: Same species saved twice
- **WHEN** a child saves Kupu-kupu on Monday and again on Tuesday
- **THEN** the journal SHALL hold one Kupu-kupu entry with `times_found = 2` and the Tuesday photo

#### Scenario: Retry after network loss
- **WHEN** the app resends a save with the same `client_id`
- **THEN** the response SHALL equal the first one and `times_found` SHALL not change

### Requirement: Levels, badges and missions in the same transaction
The save SHALL compute the explorer level from distinct non-deleted species (levels at 1, 10, 20, 30, 50), award group badges once (Serangga 10, Bunga 5, Burung 5, Kartu Nyata 3), and advance this week's active missions whose rule matches. The response SHALL be `{entry, level_up, new_badges[], mission_updates[], card_match}`. `POST /children/:childId/nature/missions/:id/claim` SHALL mark a finished mission claimed and return its sticker.

#### Scenario: Tenth species levels up
- **WHEN** a child saves their 10th distinct species
- **THEN** the response SHALL contain `level_up` with level 2

#### Scenario: Claim unfinished mission
- **WHEN** a child claims a mission whose progress is below its count
- **THEN** the response SHALL be 409 `MISSION_NOT_DONE`

### Requirement: Kartu Koleksi match
When the saved species links to an AR card, the response SHALL contain `card_match`. If the account owns the card (entitlement or free card), the system SHALL record a "Penemu" find for the child once and return the related Discovery; otherwise it SHALL return the card name only, with no price and no purchase action.

#### Scenario: Owned card gets Penemu
- **WHEN** a child saves Katak Sawah and the account owns the Katak Sawah card
- **THEN** `child_card_finds` SHALL get one row and `card_match.owned` SHALL be true

#### Scenario: Card not owned
- **WHEN** the account does not own the linked card
- **THEN** `card_match.owned` SHALL be false and the response SHALL contain no price

### Requirement: Journal read
`GET /children/:childId/nature/journal` SHALL return entries (with group, safety and card flags), level, badges, and this week's three missions picked from the active mission list.

#### Scenario: Weekly missions
- **WHEN** the journal is read on a Monday
- **THEN** it SHALL contain three missions for the week starting that Monday
