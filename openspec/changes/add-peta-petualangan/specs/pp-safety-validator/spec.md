## ADDED Requirements
### Requirement: D7 One validator in Go and Dart
The hunt validator SHALL exist as `petualangan.Validate` (Go, source of truth) and `HuntValidator.validate` (Dart, instant feedback) implementing exactly the rules R1–R12, warnings W1–W2 and normalisations N1–N4 of design.md D-VAL, with problems ordered by position (null first) then code, and both SHALL pass the same shared fixture file `validator_fixtures.json` (at least 60 cases) whose SHA-256 is pinned in both repos.

#### Scenario: Same answer on both sides
- **WHEN** a fixture case is run through Go and Dart
- **THEN** both return the same ordered problem codes, positions, details and normalised clues as the fixture's `expected`

#### Scenario: Fixture drift
- **WHEN** the fixture file in one repo differs from the other
- **THEN** the pinned-hash test fails in that repo

### Requirement: Unsafe radius rule
A clue cell SHALL be invalid (`UNSAFE_NEAR`) when its Chebyshev distance to any footprint cell of an unsafe item, or to any rasterised cell of an unsafe path, on the same layer is at most 1; footprints swap width and height for rotations 90 and 270; paths are rasterised with the integer line algorithm of design.md D-DOC.

#### Scenario: Diagonal neighbour of a stove
- **WHEN** a 1×1 kompor is at (5,5) and a clue is at (6,6)
- **THEN** the clue has `UNSAFE_NEAR` with detail `kompor`

#### Scenario: Two cells away
- **WHEN** the clue is at (7,5)
- **THEN** no unsafe problem is reported

#### Scenario: Along a road
- **WHEN** a jalan raya path runs from (0,10) to (13,10) and a clue is at (4,11)
- **THEN** the clue has `UNSAFE_NEAR` with detail `jalan_raya`

### Requirement: Unsafe rooms and blocking items
On the inside layer a clue SHALL be invalid (`UNSAFE_ROOM`) inside a room whose kind is `dapur`, `kamar_mandi`, `toilet`, `garasi`, `balkon` or `tangga`, or whose normalised name contains one of the words `dapur`, `kamar mandi`, `wc`, `toilet`, `garasi`, `balkon`, `tangga`; a clue SHALL be invalid (`BLOCKED_CELL`) under the footprint of a `blocking` item.

#### Scenario: Kitchen
- **WHEN** a clue is inside the room of kind `dapur`
- **THEN** the clue has `UNSAFE_ROOM`

#### Scenario: Under the wardrobe
- **WHEN** a clue is on a cell of the lemari footprint
- **THEN** the clue has `BLOCKED_CELL`

### Requirement: Door rules
A two-layer map without a door SHALL make every hunt on it invalid (`MAP_NEEDS_DOOR`); consecutive clues on different layers SHALL need a door joining those layers (`NO_DOOR`), and the chosen door SHALL be the first matching entry in `doors`.

#### Scenario: Missing door
- **WHEN** a map has `dalam` and `luar` and no doors
- **THEN** validation reports `MAP_NEEDS_DOOR`

### Requirement: Server is the source of truth
The server SHALL compute and store `anchor_item`, `room_id` and `crosses_door` itself, ignore client values for them, validate with the latest published pack's component metadata, and refuse `ready` with 422 `HUNT_INVALID` when any problem exists.

#### Scenario: Client sends a wrong door
- **WHEN** a client sends `crosses_door: "door_back"` for a clue that needs `door_front`
- **THEN** the stored clue has `crosses_door: "door_front"`
