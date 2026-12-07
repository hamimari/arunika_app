## ADDED Requirements
### Requirement: R2.1 Turn switch and turn colours
The drawing screen SHALL show a turn switch with the child's nickname and the parent label of this phone ("Ayah" or "Ibu"); every new item, path, label and stroke SHALL store `by` = `child` or `parent` from the current turn and SHALL show that person's colour badge (child `#C8581A` "H", parent `#245C9A` "A"/"I"). Turns SHALL be shown, not enforced.

#### Scenario: Child's turn
- **WHEN** the switch is on "hamiz" and a butterfly is placed
- **THEN** the item stores `by: "child"` and shows an orange badge

### Requirement: R2.2 Prompt after each placement
After each placement the app SHALL show and, when an Indonesian TTS voice is available, speak a prompt naming who placed what and whose turn is next ("Hebat, hamiz menaruh kupu-kupu. Sekarang giliran Ayah!"); without a voice the prompt SHALL be shown only.

#### Scenario: Parent places
- **WHEN** Ayah places a tree
- **THEN** the toast says "Ayah menaruh pohon. Sekarang giliran hamiz!"

### Requirement: R2.3 Tool tabs per layer
The outside layer SHALL show tabs Stiker, Gambar, Jalur, Penanda; the inside layer SHALL show Perabot, Mainan, Ruangan, Penanda; a tab SHALL list only visible components whose `app_tab` matches and whose `layer` matches the active layer (`keduanya` on both).

#### Scenario: Inside tabs
- **WHEN** the inside layer is active
- **THEN** the tabs are Perabot, Mainan, Ruangan, Penanda and outdoor components are not offered

### Requirement: R2.4 Place, move, rotate
Placing SHALL be tap a component then tap the map; the item SHALL snap to the nearest free cell where its footprint fits on the active layer; dragging SHALL move it; a rotate control SHALL turn it 90° only when the component is `rotatable` (footprint swaps width and height). Tap targets SHALL be at least 44 px.

#### Scenario: Rotate a sofa
- **WHEN** a 2×1 sofa is rotated
- **THEN** it stores `rot: 90` and occupies 1×2 cells

#### Scenario: Not rotatable
- **WHEN** a non-rotatable component is selected
- **THEN** no rotate control is shown

### Requirement: R2.5 Finger-drawn paths and fences
Path and fence components (`is_path`) SHALL be drawn with a finger; the stroke SHALL be simplified with Ramer-Douglas-Peucker (tolerance 0.6 cell) into 2–30 grid points; components with `connects` SHALL snap an endpoint to another path endpoint of the same component within 1 cell.

#### Scenario: Snap
- **WHEN** a new jalan setapak ends 1 cell from an existing one's end
- **THEN** the endpoints become the same grid point

### Requirement: R2.6 Undo and last-item highlight
The editor SHALL keep an operation log of up to 50 steps per session (add, move, rotate, delete, rename, colour) with an undo button, and SHALL highlight the last placed item.

#### Scenario: Undo
- **WHEN** the child places a bench and taps undo
- **THEN** the bench is removed and the previous item is highlighted

### Requirement: R2.7 Unsafe component marker
Placing an unsafe component (kompor, bak mandi, tangga, kolam, jalan raya, or any component with `unsafe`) SHALL show a red marker with hatching over its grown area (design.md D-SAFE) and the message that clues cannot go near it.

#### Scenario: Pond placed
- **WHEN** the parent places a kolam
- **THEN** the kolam and the cells around it are hatched red and the toast says clues cannot be placed near it

### Requirement: R2.8 Autosave, offline and sync
Every edit SHALL be saved to the phone (`sqflite`) within 1 second, drawing SHALL work offline, and dirty maps SHALL sync with the server when online (app start, resume, 2 s after an edit, every 60 s while editing) using revisions and merge.

#### Scenario: Offline drawing
- **WHEN** the phone is offline, the child draws, and the app is killed
- **THEN** the drawing is there on reopen and is sent when the phone is online

### Requirement: R2.9 Components from the published pack
The editor SHALL offer components from the newest installed pack (bundled pack until one is downloaded); a newly published pack SHALL be downloaded in the background and used from the next editor open; items of hidden or unknown components SHALL still render (placeholder tile when art is missing).

#### Scenario: Hidden component on an old map
- **WHEN** a map contains a component that a newer pack marks hidden
- **THEN** it still renders but is no longer offered in the picker

### Requirement: R2.10 Free colouring
The editor SHALL offer (PRD priority SHOULD) free colouring on top of the map with a 12-colour palette and three brush widths, stored as strokes per layer (max 40 strokes, 60 points each) and undoable.

#### Scenario: Colour the yard
- **WHEN** the child colours with green
- **THEN** a stroke is stored on the active layer and drawn above base art and below items

### Requirement: Map rendering
The map SHALL be painted with a `CustomPainter` per layer from `flutter_svg` pictures parsed once per pack: base art, paths (Catmull-Rom, edge and fill strokes), items sorted by bottom edge (`y + h`), labels, then overlays (hatching, pins, avatar). Only the active layer SHALL be painted. Switching layers SHALL cross-fade in 300 ms with scale 1.0 → 1.15 → 1.0 around the door. Each item and pin SHALL be a `Semantics` node ("Kasur, Kamar hamiz").

#### Scenario: Depth order
- **WHEN** a tree stands below a bench in grid order
- **THEN** the item with the larger `y + h` is painted later

### Requirement: D8 Dunia 3D tilt view
"Dunia 3D" in phase 1 SHALL be the same 2D map wrapped in a perspective `Transform` (`Matrix4.identity()..setEntry(3, 2, 0.0012)..rotateX(0.80)`, origin bottom centre) with a sky gradient behind the outside layer; items stay flat.

#### Scenario: Toggle tilt
- **WHEN** "Dunia 3D" is chosen
- **THEN** the map tilts and switching back to "2D Peta" restores the flat view without reloading

### Requirement: D2 Drawing together
The child and parent SHALL draw on the same map taking turns and each item SHALL show who placed it; documents SHALL store only `child`/`parent`, never names.

#### Scenario: Names not stored
- **WHEN** a map document is saved
- **THEN** no person name appears in any `by` field
