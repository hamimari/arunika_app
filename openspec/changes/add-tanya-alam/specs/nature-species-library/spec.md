## ADDED Requirements

### Requirement: Species entries
The system SHALL store species with: child name (Indonesian), other local names, scientific name, rank (species, genus, family), parent, group, safety level, safety message, adult first-aid note (optional), never-safe flag, optional `ar_card_id` link to Kartu Koleksi, status (`draft`, `in_review`, `live`) and versioned content (3 facts for age 3–6 and 3 for age 7–9, each ≤ 90 characters, talk prompt, optional life-cycle strip, recorded audio URLs for name, safety and every fact).

#### Scenario: Fact too long
- **WHEN** a writer saves a fact of 120 characters
- **THEN** the save SHALL be rejected with a validation error

### Requirement: Only reviewed content reaches children
The app API SHALL serve only the current version of species with status `live`. A species SHALL become `live` only after a reviewer approves its facts and safety level; every change SHALL create a new version and an audit log entry.

#### Scenario: Draft not served
- **WHEN** a recognised species has status `draft`
- **THEN** the answer SHALL use the group template with `content_source = template`

#### Scenario: Reviewer cannot approve
- **WHEN** a user with role `reviewer` calls approve
- **THEN** the response SHALL be 403

### Requirement: Content resolution without generated text
The answer SHALL be assembled only from library rows and group templates. A curated answer SHALL use the species' audio URLs and the fact set for the child's age (3–6 young, 7–9 older; a missing set falls back to the other). A species with no live entry SHALL get a template answer: the provider common name if it passes a word blocklist (else the group name), two group facts, and the strictest safety message of its group. Provider or model free text SHALL never be passed through.

#### Scenario: Seven-year-old hears the older facts
- **WHEN** a child born 7 years ago identifies a live species
- **THEN** the answer SHALL contain `facts_older`

#### Scenario: Unknown insect
- **WHEN** an insect with no library entry is recognised
- **THEN** the answer SHALL contain the insect group template facts and `content_source = template`

### Requirement: Audio generated from the reviewed text
Species versions and group templates SHALL store narration as audio URLs. `POST /admin/nature/species/:id/audio` (and the group-template equivalent) SHALL send each text field to the configured TTS API, store the result in object storage and fill the URL fields. No text-to-speech SHALL run when a child asks.

#### Scenario: Generate audio
- **WHEN** a reviewer clicks "Buat audio" on a species draft
- **THEN** every text field SHALL have an audio URL pointing to object storage

### Requirement: Audio overrides and stale clips
A generated URL SHALL be replaceable by a manual `https` audio URL, checked with a HEAD request. A clip whose text changed after it was generated SHALL be marked stale, and approval SHALL be refused while any clip is stale or missing.

#### Scenario: Manual recording
- **WHEN** a reviewer pastes a valid audio URL for the safety message
- **THEN** that URL SHALL replace the generated clip

#### Scenario: Text edited after audio
- **WHEN** a fact is edited after its clip was generated and an approver tries to approve
- **THEN** approval SHALL be refused naming the stale clip

#### Scenario: Template answer audio
- **WHEN** an answer uses the insect group template
- **THEN** the audio URLs SHALL be the insect template's clips and the name SHALL have no audio

### Requirement: Look-alikes
Each species SHALL have a list of look-alike species, used for the pick screen and for the strictest-safety rule.

#### Scenario: Look-alike raises safety
- **WHEN** the top species is `ok` and one of its look-alikes is `no_touch`
- **THEN** the answer safety SHALL be `no_touch`

### Requirement: Writing queue counter
Every template answer SHALL increment a counter per provider taxon. The writing queue SHALL list those taxa sorted by never-safe group first, then by count.

#### Scenario: Danger first
- **WHEN** a spider taxon has 3 template answers and a flower taxon has 40
- **THEN** the spider SHALL be listed first
