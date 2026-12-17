## ADDED Requirements
### Requirement: Peta view
The Momen tab SHALL open the Peta view for the child's current year of age; there is no Linimasa switch. The Peta view SHALL show one map per year of age with a start stone (Lahir or the last birthday), 12 month stones and an end landmark, and SHALL NOT use photo location data or group moments by skill area.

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

### Requirement: Semua momen
The full chronological list SHALL stay available as **Semua momen**, a sub-page reached from the Momen tab menu, with the filters Semua, Milestone, Bulanan, Tradisi and Pengukuran. When the child is past year 8 the Momen tab SHALL show this list instead of a map.

#### Scenario: Open the list
- **WHEN** the parent chooses Semua momen in the Momen menu
- **THEN** every moment is listed by age month, including moments with no photo

### Requirement: Note pins
A month whose moments have no photo, such as a measurement saved from Pertumbuhan, SHALL show a folded-note pin, and the month sheet SHALL show a note tile for each of them.

#### Scenario: Measurement only
- **WHEN** a month has only a measurement moment
- **THEN** a note pin is shown on its stone and tapping the stone lists it

### Requirement: Letters on the map
Above the map a row SHALL lead to Surat untuk anak, showing the number of sealed letters or "Tulis surat pertama". The map SHALL show a post box carrying the number of sealed letters, a sealed envelope with "Buka {tanggal}" on the month a letter opens, and a faded open envelope on the month it opened. Only the open date of a letter SHALL be read to draw it.

#### Scenario: Sealed letter
- **WHEN** a letter opens on 15 Sep 2026 and today is 20 Jun 2026
- **THEN** the month holding 15 Sep shows a sealed envelope labelled "Buka 15 Sep 2026" and the post box shows the count

### Requirement: Eight landscapes
Each year of age 1 to 8 SHALL have its own landscape and end landmark from the backoffice, drawn on the same 390 × 1640 grid, with label colours and label position per theme.

#### Scenario: Year 8
- **WHEN** a child is 7 years old
- **THEN** the year 8 map shows the night-sky landscape with its own label colours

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
