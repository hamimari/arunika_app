## ADDED Requirements

### Requirement: Narration speed levels
The dongeng page reader SHALL offer three narration speeds side by side: Pelan
(0,75×), Biasa (1×) and Cepat (1,25×). A tap on one SHALL choose it, and the
chosen one SHALL be highlighted. Each choice SHALL have a tap target of at least
44 px. With the story text hidden, one button SHALL show the chosen level and
open a menu of the three.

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
- **GIVEN** the story text is hidden on a page with audio
- **WHEN** the reader taps the speed button
- **THEN** a menu lists Pelan, Biasa and Cepat with the chosen one highlighted
- **AND** choosing one, or tapping outside, closes the menu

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

### Requirement: Full screen controls
With the story text hidden the picture SHALL fill the screen without the system
bars. Back, title, text toggle, page buttons, play, seek bar and speed button
SHALL float over it, and a tap on the picture SHALL hide or show them. While they
are hidden, a thin line along the bottom SHALL show how far the narration is.

#### Scenario: Hiding the controls
- **GIVEN** the story text is hidden and the controls are showing
- **WHEN** the reader taps the picture
- **THEN** only the picture and the progress line remain
- **AND** another tap brings the controls back

#### Scenario: Turning pages with the controls hidden
- **WHEN** the reader swipes the picture
- **THEN** the page turns and the controls stay hidden

#### Scenario: Page without audio
- **GIVEN** the current page has no audio
- **THEN** only back, title, text toggle and page buttons float over the picture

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
