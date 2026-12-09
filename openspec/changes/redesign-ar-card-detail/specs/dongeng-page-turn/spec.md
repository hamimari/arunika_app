## ADDED Requirements

### Requirement: The reader turns pages by itself while narration plays
When the narration the user started finishes, the reader SHALL turn to the next page after a short pause and play that page's narration. Narration SHALL NOT start by itself otherwise.

#### Scenario: Continue to the next page
- **WHEN** a page's narration ends and a next page exists
- **THEN** the page turns and the next narration plays

#### Scenario: Last page
- **WHEN** the narration of the last page ends
- **THEN** the reader stays there

#### Scenario: Next page has no narration
- **WHEN** the reader turns by itself onto a page without audio
- **THEN** it stays on that page

#### Scenario: Paused or turned by hand
- **WHEN** the user pauses, or turns the page themselves
- **THEN** no automatic turn or playback follows
