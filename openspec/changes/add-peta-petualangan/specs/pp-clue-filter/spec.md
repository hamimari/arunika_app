## ADDED Requirements
### Requirement: R5.7 Automatic check of shared clues
When a share is created the server SHALL check the hunt title, map name, labels, room names and every clue text with the clue filter (design.md D-FILTER: `PHONE`, `ADDRESS`, `UNSAFE_PLACE`, `RUDE`) and SHALL create a moderation hold for every hit; recorded voices SHALL be transcribed by the configured `Transcriber` and the transcript checked the same way; held fields SHALL NOT reach any guest until a moderator decides.

#### Scenario: Address in a clue
- **WHEN** a clue reads "Harta ada di rumah kami, Jl. Melati no. 12"
- **THEN** a hold with reason `ADDRESS` is created and the share is `pending_review`

#### Scenario: Unsafe place word
- **WHEN** a clue reads "Kado ada di bawah tangga"
- **THEN** a hold with reason `UNSAFE_PLACE` is created

### Requirement: Disguised text is folded first
Before any rule, both filters SHALL drop invisible and combining characters and map other-script digits and look-alike letters with the `fold` table of `clue_filter_words.json`.

#### Scenario: Full-width phone number
- **WHEN** a phone number is written with full-width digits
- **THEN** it returns `PHONE`

### Requirement: Fail-closed voice review without a transcriber
While no speech-to-text vendor is configured (`NoTranscriber`), every recorded voice in a share SHALL create a hold with reason `VOICE_UNREVIEWED` that a moderator decides by listening; the transcriber SHALL be an interface so a vendor can be added without changing sharing.

#### Scenario: Voice clue shared
- **WHEN** a hunt with one recorded clue is shared and no transcriber is configured
- **THEN** the share is `pending_review` with a `VOICE_UNREVIEWED` hold on that clue

### Requirement: Identical filter in Go and Dart
The filter SHALL be implemented in Go (`petualangan.Filter`) and Dart (`ClueFilter.check`) from the same word-list file `clue_filter_words.json`, and both SHALL pass `clue_filter_fixtures.json` (Indonesian phone and address formats, whole-word matching such as `tetangga` not matching `tangga`), with both files' SHA-256 pinned in both repos.

#### Scenario: Phone formats
- **WHEN** the texts "0812-3456-7890", "+62 812 3456 7890" and "(021) 555-1234" are checked
- **THEN** each returns `PHONE` in Go and in Dart

#### Scenario: Neighbour is not stairs
- **WHEN** "Tanya tetangga" is checked
- **THEN** no `UNSAFE_PLACE` is returned

### Requirement: Filter use outside sharing
The filter SHALL warn (not block) on private hunt saves, SHALL block library riddles in the backoffice (422 `RIDDLE_TEXT_FLAGGED`), and SHALL block share nicknames and join family labels (422 `LABEL_FLAGGED`); the app SHALL show the same reasons before sharing.

#### Scenario: Private hunt with a phone number
- **WHEN** a parent saves a private clue containing a phone number
- **THEN** the save succeeds and the response has a `TEXT_FLAGGED` warning with `PHONE`
