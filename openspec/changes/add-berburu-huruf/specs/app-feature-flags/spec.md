## ADDED Requirements
### Requirement: Berburu Huruf Flag
The backend SHALL seed the `bh_enabled` flag off, and the app SHALL treat it as fail-closed, hiding all Berburu Huruf entry points while it is off or unknown.

#### Scenario: Unknown flag
- **WHEN** the app has never fetched flags
- **THEN** Berburu Huruf is hidden
