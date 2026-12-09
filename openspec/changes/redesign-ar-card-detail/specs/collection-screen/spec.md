## ADDED Requirements

### Requirement: Cards with a sound are marked in the list
A card in the collection grid that has a sound SHALL show a speaker badge on its picture, whether locked or unlocked, announced as "Ada suara" to screen readers.

#### Scenario: Card with sound
- **WHEN** a card has a `sound_url`
- **THEN** the badge is shown

#### Scenario: Card without sound
- **WHEN** `sound_url` is empty or missing
- **THEN** no badge is shown
