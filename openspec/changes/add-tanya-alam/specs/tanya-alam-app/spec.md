## ADDED Requirements

### Requirement: Feature flag and kill switch
Tanya Alam entry points SHALL be shown only when the `tanya_alam` feature flag is on (fail-closed) and the config endpoint says enabled. When disabled by the kill switch, opening Tanya Alam SHALL show "Tanya Alam sedang istirahat".

#### Scenario: Flag off
- **WHEN** the `tanya_alam` flag is off
- **THEN** no Tanya Alam card SHALL appear on Beranda or Belajar

### Requirement: Camera capture
The camera screen SHALL be full screen with a framing guide, a spoken hint, one shutter button at least 72 px, and "N dari M foto hari ini" at the top. Gallery pick SHALL NOT be offered in this change.

#### Scenario: No gallery button
- **WHEN** the camera screen opens
- **THEN** it SHALL show no gallery button

### Requirement: On-device checks before upload
Before upload and before any quota use the app SHALL: detect faces on the device and, for any face ≥ 4 % of the image, delete the photo, record a refused capture and say "Foto orang tidak bisa ditanya, coba foto hewan atau tumbuhan"; check blur and darkness and ask for a retake; check "is it nature" with on-device labels and ask for a friendly retake. Passing photos SHALL be resized to 1024 px on the long side and re-encoded without EXIF.

#### Scenario: Photo with a face
- **WHEN** the child photographs a person
- **THEN** the photo SHALL be deleted, nothing SHALL be uploaded and the remaining count SHALL not change

#### Scenario: Blurry photo
- **WHEN** the photo fails the blur check
- **THEN** the app SHALL ask for a retake without uploading

### Requirement: Offline queue
When offline, a passing photo SHALL wait in a local queue and be identified when online; the child SHALL see "arunika akan menjawab saat ada internet". Journal entries SHALL be stored locally first and synced.

#### Scenario: Back online
- **WHEN** a queued photo exists and the phone comes online
- **THEN** the app SHALL upload and identify it and show the answer

### Requirement: Result by confidence band
High band SHALL open the result screen ("arunika yakin ini dia"); medium SHALL show up to 3 look-alikes to pick or a retake ("Hmm, arunika belum yakin. Yang mana yang paling mirip?"); low SHALL show retake tips. A progress screen SHALL appear after 1 second. No percentage SHALL be shown.

#### Scenario: Medium band
- **WHEN** identify returns band `medium`
- **THEN** the pick screen with the candidates SHALL be shown

### Requirement: Result screen
The result SHALL show the child's photo, name, group tag, play button (hidden when the clip has no URL or fails to load), one fact at a time, the safety badge, who wrote it ("Penjelasan ditulis dan diperiksa tim arunika" or "Penjelasan singkat otomatis"), "Simpan ke Jurnal", "Bukan ini?" which opens the look-alike screen, and the Pl@ntNet credit when the answer carries one.

#### Scenario: Bukan ini
- **WHEN** the child taps "Bukan ini?"
- **THEN** the wrong flag SHALL be sent and the look-alike screen SHALL open

### Requirement: Danger presentation
For `no_touch` and `poison_eat`, a full-width banner SHALL appear before the name and be read aloud first; "Panggil Ayah atau Ibu" SHALL play a loud bundled call sound; an adult first-aid card SHALL show under the banner.

#### Scenario: Caterpillar warning
- **WHEN** the safety is `no_touch`
- **THEN** the banner audio SHALL play before the name audio

### Requirement: Jurnal Alam
Jurnal Alam SHALL show today's find with "Dengarkan lagi", explorer level, weekly missions, the sticker collection and a "Foto dan Tanya" button with photos left today.

#### Scenario: Photos left shown
- **WHEN** a child has used 28 of 30 photos today
- **THEN** the "Foto dan Tanya" button SHALL show 2 photos left

### Requirement: Stickers
Each saved species SHALL be a round sticker with its newest photo. Filter chips Semua / Hewan / Tumbuhan SHALL filter stickers; danger species SHALL show a red "!", species with a Kartu Koleksi card a purple "KARTU" tag, and groups not yet found a dashed hint sticker.

#### Scenario: Danger sticker
- **WHEN** a saved species has safety `no_touch`
- **THEN** its sticker SHALL show a red "!"

### Requirement: Celebrations and card match
Level up, new badge, mission progress and the "sungguhan!" card match SHALL play in the order returned by the save API. A card the account does not own SHALL be mentioned without a price or buy button.

#### Scenario: Card match not owned
- **WHEN** the save returns `card_match.owned = false`
- **THEN** the "sungguhan!" screen SHALL show the card name with no price or buy button

### Requirement: Locked preview and first-open terms
For an account without Akses Premium, opening Tanya Alam SHALL show a locked preview. The child SHALL see "Minta Ayah atau Ibu" and no price; behind the parental gate the parent SHALL be taken to the existing Akses Premium screen, and Tanya Alam SHALL add no purchase screen of its own.

#### Scenario: Child opens Tanya Alam without Premium
- **WHEN** a child taps the Tanya Alam card on an account without Akses Premium
- **THEN** the locked preview SHALL be shown with no price and no buy button

### Requirement: First-open terms screen
For a subscribed account without a current `TANYA_ALAM` consent, opening Tanya Alam SHALL show the terms with an unticked required checkbox behind the parental gate. The continue button SHALL be enabled only when the box is ticked. At the daily limit the child SHALL hear "Besok bisa foto lagi".

#### Scenario: Terms not ticked
- **WHEN** a subscribed parent is on the terms screen and has not ticked the box
- **THEN** the continue button SHALL be disabled

### Requirement: Entry points
The app SHALL add a Tanya Alam card to the Belajar hub (same style as Angka and Huruf, opening Jurnal Alam), a featured card on Beranda under the banner with "Foto sekarang" opening the camera, and the latest find in "Lanjutkan belajar".

#### Scenario: Foto sekarang
- **WHEN** the child taps "Foto sekarang" on Beranda
- **THEN** the camera screen SHALL open
