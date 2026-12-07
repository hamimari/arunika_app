## ADDED Requirements
### Requirement: R1.1 New map from a template
"Peta baru" SHALL ask where the family plays (Rumah + halaman, Dalam rumah saja, Halaman atau taman, Sekolah), start the map from the matching live template, and name the map with an editable default ("Rumah {nickname}", "Apartemen {nickname}", "Taman dekat rumah", "TK …"; 1–40 characters). The map id SHALL be a client-minted UUID v4 so the map can be created offline, and `POST /pp/maps` SHALL be idempotent on that id for the same account.

#### Scenario: Recommended template
- **WHEN** a parent picks "Rumah + halaman" and keeps the name "Rumah hamiz"
- **THEN** a map with layers `dalam` and `luar`, the template's rooms and the door `door_front` is created and opens in the drawing screen

#### Scenario: Created offline
- **WHEN** the phone is offline and a map is created
- **THEN** the map is stored locally and sent with `POST /pp/maps` including its `doc` when the phone is online again

#### Scenario: Same id sent twice
- **WHEN** `POST /pp/maps` is repeated with the same `id` by the same account
- **THEN** the server answers 200 with the existing map and creates nothing new

### Requirement: R1.2 Layer switch with item counts
A two-layer map SHALL show a "Luar rumah / Dalam rumah" switch that shows the number of items on each layer, and switching SHALL change only the active layer.

#### Scenario: Counts on the switch
- **WHEN** the outside layer has 9 items and the inside layer 4
- **THEN** the switch shows "Luar rumah 9" and "Dalam rumah 4"

### Requirement: R1.3 Tapping the house opens the inside layer
On the outside layer, tapping an item whose component has `links_layer` (house, school) or its "Masuk" badge SHALL open the inside layer with the door cross-fade.

#### Scenario: Enter the house
- **WHEN** the child taps the house on "Luar rumah" while not placing a component
- **THEN** the map cross-fades to "Dalam rumah" with the front door as zoom origin

### Requirement: R1.4 Front door links the layers
The map document SHALL store doors that join a cell on `dalam` to a cell on `luar`; a two-layer template SHALL include `door_front`, and the inside layer SHALL show the label "Pintu depan → halaman" at the door cell.

#### Scenario: Door label
- **WHEN** the inside layer of a two-layer map is shown
- **THEN** the door cell shows "Pintu depan → halaman"

### Requirement: R1.5 Rename rooms
Rooms on the inside layer SHALL be renamable (1–24 characters) and SHALL show their name label on the map; the room keeps its `kind` for safety rules.

#### Scenario: Rename a bedroom
- **WHEN** a parent renames room "Kamar 1" to "Kamar hamiz"
- **THEN** the label shows "Kamar hamiz" and the room's kind stays `kamar`

#### Scenario: Renaming does not unlock an unsafe room
- **WHEN** a room of kind `dapur` is renamed to "Pojok baca"
- **THEN** clue pins are still refused inside it

### Requirement: R1.6 Add a layer later
A one-layer map SHALL offer "Tambah halaman" (or "Tambah dalam rumah"), which adds the missing layer from the matching template base and creates a door between the layers.

#### Scenario: Apartment adds a yard
- **WHEN** a parent taps "Tambah halaman" on an inside-only map
- **THEN** a `luar` layer and a door are added and the switch appears

### Requirement: D3 Map document format and storage
Maps SHALL be stored as a schema-1 JSON document (design.md D-DOC) with at most 2 layers (`dalam`, `luar`), 0–3 doors, at most 300 items, 20 labels and 40 paths per layer, 30 points per path and 64 KiB; the server SHALL reject unknown fields, unknown components, layer mismatches, out-of-grid footprints, duplicate ids and broken references with 422 `DOC_INVALID`, and SHALL keep a revision number that increases on every save.

#### Scenario: Unknown field
- **WHEN** a document contains `"photo": "…"` on an item
- **THEN** the server answers 422 `DOC_INVALID` with `DOC_UNKNOWN_FIELD`

#### Scenario: Too large
- **WHEN** the request body is larger than 64 KiB
- **THEN** the server answers 413 `DOC_TOO_LARGE`

### Requirement: Map revisions and conflict merge
`PUT /pp/maps/{id}` SHALL require `If-Match: <rev>`; a stale revision SHALL answer 409 `REV_CONFLICT` with the server document, and the app SHALL merge by entry id (design.md D-MERGE: deletes win, the local edit wins over an untouched server entry, additions from both sides kept) and retry once.

#### Scenario: Two phones edit
- **WHEN** phone A moved the tree and phone B added a bench from the same base revision
- **THEN** after B's retry the server document has the moved tree and the bench

#### Scenario: Delete beats move
- **WHEN** phone A deleted the kasur and phone B moved it
- **THEN** the merged document has no kasur

### Requirement: Map deletion
Deleting a map SHALL need the server parent gate, remove its hunts, clues and shares, queue their voice files for deletion, and tell the account's other phones through the `deleted` list of `GET /pp/maps` for 30 days.

#### Scenario: Delete
- **WHEN** a parent deletes "Rumah Nenek" after passing the gate
- **THEN** the map and its hunts disappear on this phone and on the other phone at its next sync
