## ADDED Requirements
### Requirement: Delete Berburu Huruf Data
Account deletion SHALL remove the children's Berburu Huruf hunts, checks, quota rows, Kamus metadata, letter stats and missing-label rows.

#### Scenario: Parent deletes the account
- **WHEN** the deletion runs
- **THEN** no `bh_*` row references the deleted children
