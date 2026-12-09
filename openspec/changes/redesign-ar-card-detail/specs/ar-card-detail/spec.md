## MODIFIED Requirements

### Requirement: AR card detail screen before AR launch
The app SHALL open `ArCardDetailScreen` when the user opens an unlocked AR card. The screen SHALL show the card picture on its background colour as a stage, back and favourite buttons over it, a sheet below it holding the card name, its category and one "Fakta seru" card, and a "Hidupkan dengan AR" button fixed at the bottom that pushes `ArCoreSurfacePlaceScreen`.

#### Scenario: Detail screen shows card content
- **WHEN** the user opens an unlocked AR card
- **THEN** the picture, the name, the category, the fun fact and "Hidupkan dengan AR" are shown

#### Scenario: Picture missing
- **WHEN** the card has no picture or it fails to load
- **THEN** the card emoji is shown on the stage

#### Scenario: AR button launches AR
- **WHEN** the user taps "Hidupkan dengan AR"
- **THEN** `ArCoreSurfacePlaceScreen` is pushed with the card's `modelUrl` and `soundUrl`

## ADDED Requirements

### Requirement: Name and category pill
The sheet SHALL show the card name and, when the card has a category, a pill with the category name and an icon.

#### Scenario: Category known
- **WHEN** the card has a category
- **THEN** its name is shown in the pill

#### Scenario: No category
- **WHEN** the card has none
- **THEN** no pill is shown

### Requirement: Fun fact card
The sheet SHALL show one "Fakta seru" card. Its lead SHALL be the first sentence of the card's first fact, in bold. The rest of that fact and every other fact SHALL be the detail: two lines are shown, and "Baca selengkapnya" SHALL open all of it, with "Tutup" at its end to close it again. The button SHALL be shown only when there is more than the two lines. With no facts the card description SHALL be the fact; with neither, the card SHALL be hidden.

#### Scenario: Open and close the detail
- **WHEN** the user taps "Baca selengkapnya", then "Tutup"
- **THEN** all the detail shows, then only two lines again

#### Scenario: Nothing more to read
- **WHEN** the fact is one sentence, or its detail fits two lines and there are no other facts
- **THEN** there is no "Baca selengkapnya"

#### Scenario: Description fallback
- **WHEN** the card has no facts but has a description
- **THEN** the description is the fact

#### Scenario: Nothing to show
- **WHEN** the card has no facts and no description
- **THEN** no fact card is shown and the AR button still is

#### Scenario: Small phone with large text
- **WHEN** the screen is small, the system text size is large and the detail is open
- **THEN** nothing overflows, the detail scrolls and the AR button is still reachable

### Requirement: Read the fact aloud
The fact card SHALL have a speaker button when at least one fact has a recording. Tapping it SHALL play the recordings of the facts that have one, in order, one after the other. Nothing SHALL play by itself.

#### Scenario: Read all
- **WHEN** the user taps the speaker and the first recording ends
- **THEN** the next recording plays, and the button is idle after the last

#### Scenario: Stop
- **WHEN** the user taps the speaker while it reads
- **THEN** it stops and no further recording starts

#### Scenario: No recording
- **WHEN** no fact has a recording
- **THEN** there is no speaker

#### Scenario: Recording cannot load
- **WHEN** a recording fails to load
- **THEN** "Suara belum bisa diputar." is shown and the button is idle

#### Scenario: Leaving the page
- **WHEN** the user goes back or opens AR while it reads
- **THEN** the sound stops

### Requirement: Favourite a card on this phone
The heart button SHALL toggle a favourite saved on the device and show which state it is in.

#### Scenario: Favourite is remembered
- **WHEN** the user taps the heart, leaves and reopens the card
- **THEN** the heart is still filled

#### Scenario: Remove
- **WHEN** the user taps a filled heart
- **THEN** it is empty and the card is no longer saved
