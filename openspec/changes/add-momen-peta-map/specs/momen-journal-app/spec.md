## ADDED Requirements
### Requirement: Peta view
The Momen tab SHALL offer a `Linimasa | Peta` switch showing the same moments, opening on Peta until the parent chooses otherwise. The Peta view SHALL show one map per year of age with a start stone (Lahir or the last birthday), 12 month stones and an end landmark, and SHALL NOT use photo location data or group moments by skill area.

#### Scenario: First year of a 5 month old
- **WHEN** a parent opens Peta for a child aged 5 months
- **THEN** stones up to month 4 are solid, month 5 is larger with the child's avatar and "{nama} di sini · 5 bulan", and months 6–11 are dashed with a camera mark

#### Scenario: Month without moments
- **WHEN** a past month has no moment
- **THEN** it shows "+ Tambah foto" and no wording about being missed or late

#### Scenario: Several and locked moments
- **WHEN** a month has three moments
- **THEN** one pin with a count badge of 3 is shown
- **AND** a month whose only moments are locked shows a padlock instead of a photo

#### Scenario: Year switcher
- **WHEN** the child is one year old or more
- **THEN** the parent can switch between the years the child has lived, and no later year

### Requirement: Tradition flags on the map
Events from the Acara list that have a month SHALL appear as flags on that month, faded when in the future, and SHALL NOT appear when the family has turned the event off.

#### Scenario: Event turned off
- **WHEN** the family turned off Tedhak siten
- **THEN** no Tedhak siten flag is shown

### Requirement: Month sheet
Tapping a stone SHALL open a sheet with the month's date range, its moments, the nearest measurement with a link to the growth chart, and "Tambah momen di bulan ini".

#### Scenario: Add from a past month
- **WHEN** the parent taps "Tambah momen di bulan ini" on month 4
- **THEN** the editor opens with a date inside month 4

### Requirement: Accessible and calm map
Each stone SHALL be a button labelled with its month and moment count, read by TalkBack in age order. Map motion SHALL be off when the phone asks to reduce motion.

#### Scenario: Reduce motion
- **WHEN** reduce motion is on
- **THEN** the avatar, balloons, clouds, butterflies and current stone do not move
