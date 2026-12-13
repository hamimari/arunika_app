## ADDED Requirements

### Requirement: Narration speed levels
The dongeng page reader SHALL offer three narration speeds side by side: Pelan
(0,75×), Biasa (1×) and Cepat (1,25×). A tap on one SHALL choose it, and the
chosen one SHALL be highlighted. Each choice SHALL have a tap target of at least
44 px and be available both with the story text shown and hidden.

#### Scenario: Choosing a slower speed
- **GIVEN** the level is 1×
- **WHEN** the reader taps 0,75×
- **THEN** 0,75× is highlighted
- **AND** narration plays at 0,75×

#### Scenario: Changing speed during narration
- **GIVEN** a page is being narrated
- **WHEN** the reader taps another speed
- **THEN** narration continues from the same position at the new speed

#### Scenario: Text hidden
- **WHEN** the reader hides the story text on a page with audio
- **THEN** the speed choices are still shown

#### Scenario: Page without audio
- **WHEN** the current page has no audio
- **THEN** only the previous and next page buttons are shown

### Requirement: Narration seek bar
On a page with audio the reader SHALL show a seek bar with the elapsed and total
listening time at the chosen speed. Dragging it SHALL move the narration.

#### Scenario: Slower speed takes longer
- **GIVEN** a 12 second recording 4 seconds in
- **WHEN** the reader chooses 0,75×
- **THEN** the times read 0:05 and 0:16

#### Scenario: Going back after the end
- **GIVEN** a page has finished its narration
- **WHEN** the reader drags the seek bar back
- **THEN** the page does not turn by itself
- **AND** narration waits for play

### Requirement: Narration speed applies to every page
The chosen speed SHALL apply to each page's narration, including pages that
start by themselves after an automatic page turn.

#### Scenario: Automatic page turn
- **GIVEN** the level is 0,75×
- **WHEN** a page finishes and the next page starts reading itself
- **THEN** the next page is narrated at 0,75×

### Requirement: Narration speed is remembered
The app SHALL store the chosen level on the device and use it for every dongeng,
including after a restart. When no level has been stored, or the stored value is
not one of the three levels, the app SHALL use 1×.

#### Scenario: First use
- **GIVEN** no level has been chosen on this device
- **WHEN** a dongeng with audio is opened
- **THEN** 1× is highlighted

#### Scenario: Reopening the app
- **GIVEN** the reader chose 0,75×
- **WHEN** the app is restarted and another dongeng is opened
- **THEN** 0,75× is highlighted and narration plays at 0,75×
