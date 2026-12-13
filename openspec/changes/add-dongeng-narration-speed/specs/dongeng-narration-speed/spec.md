## ADDED Requirements

### Requirement: Narration speed levels
The dongeng page reader SHALL offer three narration speeds: Pelan (0.75×),
Sedang (0.9×) and Normal (1×). A button showing the current level SHALL move to
the next one on each tap, in the order Normal, Sedang, Pelan, Normal. The button
SHALL have a tap target of at least 44 px and be available both with the story
text shown and hidden.

#### Scenario: Choosing a slower speed
- **GIVEN** the level is Sedang
- **WHEN** the reader taps the speed button
- **THEN** the button shows Pelan
- **AND** narration plays at 0.75×

#### Scenario: Changing speed during narration
- **GIVEN** a page is being narrated
- **WHEN** the reader taps the speed button
- **THEN** narration continues from the same position at the new speed

#### Scenario: Text hidden
- **WHEN** the reader hides the story text on a page with audio
- **THEN** the speed button is still shown

#### Scenario: Page without audio
- **WHEN** the current page has no audio
- **THEN** no speed button is shown

### Requirement: Narration speed applies to every page
The chosen speed SHALL apply to each page's narration, including pages that
start by themselves after an automatic page turn.

#### Scenario: Automatic page turn
- **GIVEN** the level is Pelan
- **WHEN** a page finishes and the next page starts reading itself
- **THEN** the next page is narrated at 0.75×

### Requirement: Narration speed is remembered
The app SHALL store the chosen level on the device and use it for every dongeng,
including after a restart. When no level has been stored, or the stored value is
not one of the three levels, the app SHALL use Sedang.

#### Scenario: First use
- **GIVEN** no level has been chosen on this device
- **WHEN** a dongeng with audio is opened
- **THEN** the button shows Sedang

#### Scenario: Reopening the app
- **GIVEN** the reader chose Pelan
- **WHEN** the app is restarted and another dongeng is opened
- **THEN** the button shows Pelan and narration plays at 0.75×
