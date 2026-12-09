## MODIFIED Requirements

### Requirement: Audio playback state reset on completion
In `ArCardDetailScreen`, the fact speaker SHALL return to its idle state when the last recording finishes playing naturally, without a second tap.

#### Scenario: Button resets after natural playback end
- **WHEN** the last recording reaches its end
- **THEN** the speaker shows its idle icon again

#### Scenario: Replay after completion
- **WHEN** the user taps the speaker again
- **THEN** the reading starts again from the first recording
