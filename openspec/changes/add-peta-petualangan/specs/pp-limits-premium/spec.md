## ADDED Requirements
### Requirement: D9 Free and Akses Premium limits
Free accounts SHALL have at most 2 maps, hunts of at most 3 riddle clues plus the treasure, and the templates "Rumah + halaman" and "Dalam rumah saja"; Akses Premium accounts SHALL have unlimited maps, up to 10 clues plus the treasure, and all templates and hunt ideas; playdate sharing and recorded voice SHALL be free for both. The server SHALL enforce these with `HasActiveSubscription` (403 `PREMIUM_REQUIRED` or validator problem `PREMIUM_REQUIRED`), and the app SHALL mirror them from the cached profile.

#### Scenario: Third map on free
- **WHEN** a free account with 2 maps creates a third
- **THEN** the server answers 403 `PREMIUM_REQUIRED` with `limit: "maps"`

#### Scenario: Fourth clue on free
- **WHEN** a free account makes a hunt with 4 riddle clues ready
- **THEN** the server answers 422 `HUNT_INVALID` including `PREMIUM_REQUIRED`

#### Scenario: Sekolah template on free
- **WHEN** a free account picks "Sekolah"
- **THEN** the card shows a lock and creation is refused without Premium

### Requirement: Downgrade keeps existing content
When Akses Premium ends, existing maps and ready hunts SHALL stay readable, editable (maps) and playable; only creating more maps, saving hunts above 3 clues and using Premium templates or ideas SHALL be refused.

#### Scenario: Premium expired
- **WHEN** a former Premium family with 4 maps opens the hub
- **THEN** all 4 maps and their ready hunts can be played

### Requirement: Upgrade offers only for parents
Upgrade offers SHALL appear only after the parent gate (existing `/premium` route behind `ParentalGateGuard`) and never on child-facing screens (drawing, play, end screen); child screens SHALL show only a lock with "Minta Ayah atau Ibu".

#### Scenario: Child taps a locked template
- **WHEN** a child taps the locked "Sekolah" card
- **THEN** the gate is shown before any price or purchase screen
