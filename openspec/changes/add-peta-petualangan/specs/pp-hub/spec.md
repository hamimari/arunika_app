## ADDED Requirements
### Requirement: D1 Name and Belajar card
The feature SHALL be called "Peta Petualangan" and SHALL appear as a card on the Belajar hub (menu key `peta`, flag `peta_petualangan`) with the subtitle "{n} perburuan siap" when ready hunts exist, else "Gambar petamu, sembunyikan harta karun!"; tapping it SHALL open the hub inside the Belajar tab.

#### Scenario: Ready hunt
- **WHEN** one hunt is ready
- **THEN** the Belajar card reads "1 perburuan siap"

### Requirement: Peta Petualangan hub
The hub SHALL show the hunt ready to play ("SIAP DIMAINKAN", who made it, layers used, clue split and estimated minutes, "Mulai berburu"), "Peta kita" with each map's name and who drew it (turn-colour avatars), "Gambar peta baru", "Main bareng teman" with "Gabung" (hidden when `pp_sharing` is off), received hunts, and "Harta yang sudah ditemukan" (trophies with dates).

#### Scenario: No maps yet
- **WHEN** the family has no maps
- **THEN** the hub shows "Gambar peta baru" as the main action

### Requirement: Role swap entry
The end of a hunt SHALL offer "Gantian: {nickname} sembunyikan untuk {parent label}", which opens a new hunt on the same map in role-swap mode.

#### Scenario: Start role swap
- **WHEN** "Gantian" is tapped
- **THEN** the gate is asked and a new hunt with `created_by: "child"` opens in the editor

### Requirement: Push links
Push messages with `link_type: "pp"` SHALL open the matching place: `share` (owner's share screen), `received` (received hunts), `hunt` (hunt editor after the gate), `pack` (silent: start a pack check).

#### Scenario: Join request push
- **WHEN** the owner taps a `pp_join_request` push
- **THEN** the app asks the gate and opens that share's approval list
