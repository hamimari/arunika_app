## ADDED Requirements
### Requirement: D4 Storybook components from the arunika library only
Families SHALL build maps only by placing ready-made illustrated components, base art and labels from the published library managed by the arunika team; the app SHALL offer no way to import images or artwork, and map documents SHALL reference components only by id.

#### Scenario: No image import
- **WHEN** a parent looks for a way to add their own picture to the map
- **THEN** the editor offers only library components, labels and colouring

### Requirement: R6.1 Component library
The backend SHALL keep a library of illustrated components (32 seeded from design p12) grouped as Stiker & hewan, Alam, Bangunan, Taman bermain, Jalur, Perabot, Mainan, Ruang khusus, Penanda.

#### Scenario: Seeded library
- **WHEN** V79 has run
- **THEN** `pp_components` holds 32 rows including `kompor`, `bak_mandi`, `tangga`, `kolam` and `jalan_raya` marked unsafe

### Requirement: R6.2 Component fields
Each component SHALL have name, group, app tab, layer (`dalam`, `luar`, `keduanya`), grid size w×h (1–4), path flag, unsafe, blocking, rotatable, auto-connect, links-layer and visible flags, editable by `pp_content` admins; the id SHALL be immutable and components SHALL never be deleted.

#### Scenario: Edit a component
- **WHEN** a content admin changes Kulkas to blocking
- **THEN** the change is saved and shown as "berubah sejak paket terakhir"

### Requirement: R6.3 SVG upload with allow-list
SVG artwork SHALL be uploaded per component (max 40 KiB; base art 80 KiB) and SHALL pass the allow-list of design.md D-PACK (viewBox present, no DOCTYPE/ENTITY, no script, foreignObject, event attributes, external references or non-fragment `href`, at most 50 `<use>` elements and no `<use>` of something that holds a `<use>`); rejected files SHALL name the reason. The backoffice SHALL preview the art on the grid at its size.

#### Scenario: Script inside SVG
- **WHEN** an SVG containing `<script>` is uploaded
- **THEN** the server answers 422 `SVG_INVALID` with reason `element:script`

#### Scenario: External image
- **WHEN** an SVG has `<use href="https://evil/x.svg#a">`
- **THEN** the server answers 422 `SVG_INVALID` with reason `href`

### Requirement: R6.4 Versioned immutable packs
Publishing SHALL validate every component and base, build `packs/komponen/v{n}.zip` (manifest plus one SVG per component and base; max 3 MiB), store its SHA-256, and never remove a component (hidden ones stay with `visible: false`); apps SHALL fetch `GET /pp/packs/latest` on start (at most every 6 hours) and on hub open, download on Wi-Fi (or on mobile data when an open map needs a missing component), verify size and hash, and keep rendering old maps.

#### Scenario: Pack published
- **WHEN** a content admin publishes pack 5
- **THEN** apps that open the hub download v5, verify its hash and use it from the next editor open

### Requirement: Safe pack installation in the app
The app SHALL install a pack only after verifying size and SHA-256, and SHALL reject the whole pack on any entry name outside `manifest.json` / `svg/{id}.svg`, more than 200 entries, duplicate names, an entry above 100 KiB (manifest 512 KiB), more than 8 MiB uncompressed, or an SVG hash mismatch; files SHALL be written to paths built from validated ids into a temporary directory that is renamed into place; each SVG SHALL be re-checked with the allow-list before rendering.

#### Scenario: Zip slip
- **WHEN** a pack contains an entry `../../shared_prefs/x.xml`
- **THEN** nothing is written and the previous pack stays in use

### Requirement: Bundled first pack
The app build SHALL bundle a pack (version 0) so drawing works offline from the first launch.

#### Scenario: First launch offline
- **WHEN** the app is installed and opened offline
- **THEN** the drawing screen offers the bundled components

### Requirement: R6.8 Unsafe change impact
Turning a component's unsafe flag on SHALL show in the backoffice how many existing hunts have a pin within 1 cell of it; publishing such a pack SHALL need explicit confirmation and SHALL mark those ready hunts `needs_review` with the affected pins `needs_move`, and the parent SHALL be pushed "Pindahkan titik perburuan" and shown "Pindahkan titik ini" before the next play.

#### Scenario: Kulkas becomes unsafe
- **WHEN** a pack is published with Kulkas newly unsafe and 12 hunts have a pin next to a kulkas
- **THEN** those 12 hunts become `needs_review`
