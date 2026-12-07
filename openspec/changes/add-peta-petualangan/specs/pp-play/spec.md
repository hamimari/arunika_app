## ADDED Requirements
### Requirement: R4.1 Only found clues on the map
During play the map SHALL show only found clues (green ticks) and the child's avatar at the last found clue; the positions of the current and future clues SHALL NOT be passed to the map widget, the tilt view or `Semantics`.

#### Scenario: Accessibility tree
- **WHEN** a screen reader reads the play map before clue 2 is found
- **THEN** no node describes the location of clue 2 or later clues

### Requirement: R4.2 Current layer with label
The map SHALL show the layer of the current clue with the label "⌂ Di dalam rumah" or "✿ Di halaman" and SHALL switch layers automatically when the current clue changes layer.

#### Scenario: Next clue outside
- **WHEN** clue 3 is on `luar` and the child moves on from clue 2 on `dalam`
- **THEN** the map switches to the outside layer labelled "✿ Di halaman"

### Requirement: R4.3 Door banner
When the next clue has `crosses_door`, the app SHALL enter the `move` state and show a banner "Petunjuk berikutnya di luar rumah! Keluar lewat pintu depan bersama Ayah atau Ibu." (or "…di dalam rumah! Masuk lewat pintu depan bersama Ayah atau Ibu."), then continue after 3 seconds or a tap.

#### Scenario: Cross the door
- **WHEN** a parent confirms clue 2 and clue 3 crosses the door
- **THEN** the banner shows with the layer cross-fade before clue 3's card

### Requirement: R4.4 Clue card
The clue card SHALL show the clue text at least 20 sp, a "Dengar" button that replays the recorded voice or riddle audio (or the TTS reading of typed text), and "Bantuan gambar" that shows the anchor component's artwork at 160 px.

#### Scenario: Picture help
- **WHEN** the child taps "Bantuan gambar" on a kasur clue
- **THEN** the kasur artwork is shown at 160 px

### Requirement: R4.5 Parent confirmation
"Ketemu!" SHALL open a confirmation "Ayah atau Ibu, sudah ketemu?" with "Belum" (back to the clue) and "Benar!" (next step); wrong finds SHALL never be called "salah".

#### Scenario: Not yet
- **WHEN** the parent taps "Belum"
- **THEN** the same clue card is shown again with no negative wording

### Requirement: R4.6 2D and Dunia 3D views
Play SHALL offer "2D Peta" and "Dunia 3D"; the 3D view SHALL be the tilt of design.md D8 (inside looks like a dollhouse) and SHALL receive the same filtered inputs as the 2D view.

#### Scenario: Switch view during play
- **WHEN** the child switches to "Dunia 3D"
- **THEN** the same ticks and avatar are shown tilted and no hidden clue appears

### Requirement: R4.7 Progress
Play SHALL show a progress bar and "{found} dari {N} ditemukan" (N includes the treasure), and the card title "Petunjuk {i} dari {N−1}" or "Petunjuk terakhir: harta karun!".

#### Scenario: Progress text
- **WHEN** 2 of 4 steps are confirmed
- **THEN** the header reads "2 dari 4 ditemukan"

### Requirement: R4.8 End screen
After the treasure is confirmed the app SHALL show the treasure animation, "Harta karun ketemu!", "{nickname} menemukan {N−1} petunjuk dalam {minutes} menit", the "Pemburu Harta" sticker with its trophy number, and buttons "Gantian: {nickname} sembunyikan untuk {parent label}" (role swap), "Main lagi" and "Ajak teman main" (sharing, behind the gate; hidden when `pp_sharing` is off or the hunt is a received one); the finish SHALL be queued to `POST /pp/plays/{id}/finish` and the trophy added to the trophy list.

#### Scenario: Finish offline
- **WHEN** the treasure is confirmed offline
- **THEN** the end screen shows the sticker and the finish call is sent later

### Requirement: R4.9 Pause and resume the same day
Play state SHALL be saved after every transition; reopening the hunt on the same device-local date SHALL resume (a pending confirmation resumes at its clue card, a door banner is shown again); on a later date the hunt SHALL restart.

#### Scenario: App killed mid-hunt
- **WHEN** the app is killed in `confirm(2)` and reopened the same day
- **THEN** play resumes at clue 2 with 1 found

#### Scenario: Next day
- **WHEN** the hunt is reopened after midnight
- **THEN** it starts from clue 1

### Requirement: R4.10 Offline play
A ready hunt SHALL be downloaded with its clues, riddle audio and voice files, and SHALL be playable fully offline; play tracking calls SHALL be queued and sent when online.

#### Scenario: Airplane mode
- **WHEN** a downloaded hunt is played in airplane mode
- **THEN** every clue, voice and picture help works

### Requirement: Play state machine
Play SHALL follow the states and transitions of design.md D-PLAY (`clue`, `confirm`, `move`, `treasure`, `confirmTreasure`, `done`), entering `move` only when the next clue has `crosses_door`.

#### Scenario: No door crossing
- **WHEN** clues 1 and 2 are both on `dalam`
- **THEN** confirming clue 1 goes straight to `clue(2)`

### Requirement: Play tracking
The server SHALL record plays by client UUID (idempotent), only for ready hunts of the caller or active shares where the caller is an approved guest, never lower `found`, and treat the first finish as final.

#### Scenario: Guest plays a shared hunt
- **WHEN** an approved guest posts `POST /pp/shares/{id}/plays`
- **THEN** a play with `share_id` is stored and counted for the owner's "dimainkan 1x"
