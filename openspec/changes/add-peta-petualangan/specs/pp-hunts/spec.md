## ADDED Requirements
### Requirement: R3.1 Hunt editor behind the server parent gate
Opening the hunt editor and every hunt write (create, save, ready, delete, voice upload or delete) SHALL require a valid server parent-gate token (`X-Parent-Gate`). In role-swap mode ("Gantian") the child MAY place pins and pick library riddles, recording SHALL be disabled, and the parent SHALL pass the gate again to tick the checklist and make the hunt ready.

#### Scenario: Child opens the editor
- **WHEN** the editor is opened without a gate token from the last 10 minutes
- **THEN** the server gate question is shown and the editor stays closed until it is answered

#### Scenario: Write without a token
- **WHEN** `PUT /pp/hunts/{id}` is called without `X-Parent-Gate`
- **THEN** the server answers 403 `PARENT_GATE_REQUIRED` and stores nothing

#### Scenario: Role swap
- **WHEN** the hunt is created from "Gantian: hamiz sembunyikan untuk Ayah"
- **THEN** the record button is hidden, `created_by` is `child`, and "Siap dimainkan" asks for the gate

### Requirement: R3.2 Pins on either layer with layer and room
Tapping the map SHALL add a numbered clue pin on the current layer; the clue list SHALL show each pin's layer and room in capitals ("DALAM · KAMAR HAMIZ", "LUAR · HALAMAN"), using the room the server or the shared rule (first room containing the cell) computes.

#### Scenario: Pin in a bedroom
- **WHEN** a pin is placed inside room "Kamar hamiz" on the inside layer
- **THEN** the list shows "DALAM · KAMAR HAMIZ"

### Requirement: R3.3 Treasure and clue count
The last pin SHALL be the treasure (★); a hunt SHALL have 2–10 riddle clues plus exactly one treasure, positions 1..N without gaps (free accounts at most 3 riddle clues).

#### Scenario: Too few clues
- **WHEN** a hunt has one riddle clue and the treasure
- **THEN** "Siap dimainkan" is refused with `TOO_FEW_CLUES`

### Requirement: R3.4 Anchor and riddle suggestions
Each pin SHALL be attached to the nearest safe, non-path item on its layer within 2 cells (design.md D-VAL N1), and the editor SHALL offer up to 3 live riddles for that item's component and the child's age from `GET /pp/riddles`.

#### Scenario: Pin next to the bed
- **WHEN** a pin is placed one cell from the kasur
- **THEN** the pin's anchor is the kasur and up to three kasur riddles are offered

### Requirement: R3.5 Recorded or typed clue
The parent SHALL be able to record their own voice for any clue (AAC ADTS, max 30 seconds, auto-stop) or type a clue (max 200 characters) that is read aloud with the on-device Indonesian voice when available. The server SHALL accept only ADTS AAC up to 200 KiB and 30.5 s and SHALL generate the storage key itself.

#### Scenario: Record
- **WHEN** Ayah records 12 seconds for clue 2
- **THEN** the upload is stored privately and clue 2 shows a voice badge with "0:12"

#### Scenario: Wrong format
- **WHEN** an MP4 file is uploaded as a voice
- **THEN** the server answers 422 `VOICE_INVALID` with reason `not_aac`

### Requirement: R3.6 Door line when the next clue is on the other layer
When a clue is on a different layer from the previous one, the server SHALL set `crosses_door` to the first door joining the two layers, the clue text shown and spoken SHALL start with the door line ("Sekarang keluar lewat pintu depan!" to `luar`, "Sekarang masuk ke dalam rumah!" to `dalam`) unless it already starts with "Sekarang", and play SHALL show the door hint.

#### Scenario: Bedroom to slide
- **WHEN** clue 2 is on `dalam` and clue 3 on `luar`
- **THEN** clue 3 has `crosses_door: "door_front"` and its card starts with "Sekarang keluar lewat pintu depan!"

### Requirement: R3.7 No pins near unsafe components
The editor SHALL refuse a pin on or within 1 grid cell of an unsafe item or unsafe path, inside an unsafe room, or under a blocking item, and SHALL explain why ("Dekat kompor: petunjuk tidak boleh di sini."); the server SHALL enforce the same rules (pp-safety-validator).

#### Scenario: Tap next to the stove
- **WHEN** the parent taps the cell beside the kompor
- **THEN** no pin is added and the reason is shown

### Requirement: R3.8 Safety checklist before ready
"Siap dimainkan" SHALL be enabled only when four boxes are ticked: "Semua titik bisa dijangkau tanpa memanjat", "Tidak ada petunjuk di dapur, kamar mandi, tangga, kolam, atau jalan raya", "Pintu depan aman dilewati anak, dan ada orang dewasa di halaman", "Hadiah kecil sudah disembunyikan"; the server SHALL refuse ready with `CHECKLIST_INCOMPLETE` otherwise.

#### Scenario: Unticked box
- **WHEN** three boxes are ticked
- **THEN** the button reads "Centang semua dulu" and the server would refuse ready

### Requirement: R3.9 Apply a hunt idea
The editor SHALL offer live hunt ideas (Premium ones locked for free accounts); applying an idea SHALL place, for each step in order, a pin on the step's layer next to the first item (document order) of the step's component: candidate cells are those at Chebyshev distance 1 from its footprint, then distance 2, each ring scanned row by row (y ascending, then x ascending), and the first candidate that passes validator rules R5 and R7–R10 is used; skip steps whose component is not on the map, end with the treasure, and leave the result as an editable draft.

#### Scenario: Idea "Dari kamar ke halaman"
- **WHEN** the map has kasur, sofa, perosotan and bunga
- **THEN** four pins are placed in that order, the last as treasure

### Requirement: Hunt save, ready and re-check
`PUT /pp/hunts/{id}` SHALL store a draft and return problems and warnings; `POST /pp/hunts/{id}/ready` SHALL succeed only with no problems and the current map revision; after a map save or pack publish, ready hunts that fail SHALL become `needs_review` with the failing pins marked `needs_move`, and play SHALL be blocked until fixed.

#### Scenario: Map edit breaks a hunt
- **WHEN** a kompor is placed next to clue 2 of a ready hunt and the map is saved
- **THEN** the hunt becomes `needs_review`, clue 2 shows "Pindahkan titik ini", and the hunt cannot be started

### Requirement: D5 Riddle clues only in phase 1
Phase 1 clues SHALL be riddles confirmed by a parent; the clue kinds `kartu` and `alam` SHALL exist in the schema and SHALL be refused by the API with `KIND_NOT_AVAILABLE`.

#### Scenario: Kartu clue sent
- **WHEN** a clue with `kind: "kartu"` is saved
- **THEN** the response lists `KIND_NOT_AVAILABLE` for that clue
