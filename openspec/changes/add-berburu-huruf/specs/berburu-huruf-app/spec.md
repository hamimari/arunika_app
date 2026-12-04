## ADDED Requirements
### Requirement: Huruf Hub With Berburu Huruf
When `bh_enabled` is on, the Belajar Huruf screen SHALL show the Berburu Huruf mission card, the Kamus Rumahku strip, the free basic-letter continue card and the A–Z grid with a dot on letters that have Kamus words.

#### Scenario: Free child with today's hunt unused
- **WHEN** a free child opens Belajar Huruf
- **THEN** the mission card shows today's letter, "Mulai berburu" and "Gratis 1 kali hari ini"

#### Scenario: Flag off
- **WHEN** `bh_enabled` is off
- **THEN** the mission card and the Kamus strip are hidden and Belajar Huruf works as before

### Requirement: Hunt Mission
The app SHALL show the mission for the chosen level (1 Bunyi huruf, 2 Suku kata, 3 Susun huruf) with a tappable letter or syllable sound, three example objects, a safety note and "Ganti huruf"; levels 2 and 3 SHALL open BhPaywall for free users.

#### Scenario: Quota exhausted
- **WHEN** a free child taps "Mulai berburu" and the backend answers 402 quota
- **THEN** BhPaywall opens with "sudah menemukan 1 benda hari ini!"

### Requirement: Recognition Pipeline
The app SHALL check a photo on device first, then with the server when unsure and online, then with a 3-picture picker, through `CheckBloc` states `aiming → checkingLocal → checkingServer → picking → right | otherLetter | unsafe | failed`, and SHALL blur faces before any upload.

#### Scenario: Confident on device
- **WHEN** the on-device labeller maps the photo to "bola" with confidence ≥ 0.80
- **THEN** the result is decided without a network call

#### Scenario: Offline and unsure
- **WHEN** the device is unsure and there is no network
- **THEN** the picker is shown directly

#### Scenario: Face in photo
- **WHEN** a face is detected
- **THEN** it is blurred in the 512 px image before upload; if detection fails, nothing is uploaded

#### Scenario: Unsafe object
- **WHEN** the word is flagged unsafe
- **THEN** the app shows "minta Ayah atau Ibu", gives no star and never spells the word

### Requirement: Result Screens
The app SHALL show Benar with letter-by-letter spelling playback (syllables, word, English when allowed), "Cari lagi" and "Simpan ke Kamus Rumahku"; Bukan itu with the recognised word's first letter highlighted, "Simpan … ke halaman X", suggestions for the target letter and "Bukan …? Beri tahu kami"; and Susun (level 3) where the child builds the word from shuffled letters.

#### Scenario: Other letter
- **WHEN** the target is B and the photo is "gelas"
- **THEN** the app shows "Hmm, ini gelas!" and "Gelas dimulai dengan huruf G, bukan B."

#### Scenario: Susun wrong letter
- **WHEN** the child taps a letter that is not next
- **THEN** the tile shakes and the slot stays empty

### Requirement: Kamus Rumahku
The app SHALL keep Kamus photos only on the device, list letter pages A–Z with counts and the "x / 26 huruf punya kata" progress, play each word, and sync only metadata; Kamus entries and photos SHALL stay when the subscription lapses.

#### Scenario: Save to Kamus
- **WHEN** the child taps "Simpan ke Kamus Rumahku"
- **THEN** the photo is saved under app documents and the entry appears on the letter's page

### Requirement: Parent Report
The app SHALL show "Laporan huruf" behind the parental gate with totals, letter mastery (lancar, sedang belajar, belum), PAUD goals, next-week suggestion and settings (level, English, Kamus export, delete photos).

#### Scenario: Free parent
- **WHEN** a free parent opens the report
- **THEN** totals are shown and the rest invites Akses Premium

### Requirement: Offline Hunts And Sync
The app SHALL allow levels 1 and 3 offline with on-device checks, queue results, sync them when online, and allow one offline hunt per day for free children holding a valid quota token.

#### Scenario: Back online
- **WHEN** the network returns
- **THEN** queued hunts and checks are sent in order and removed after success
