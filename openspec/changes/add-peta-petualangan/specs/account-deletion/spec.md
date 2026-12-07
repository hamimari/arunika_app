## ADDED Requirements
### Requirement: Delete Peta Petualangan data
Account deletion SHALL remove every Peta Petualangan row of the account (maps, hunts, clues, plays as player, shares as owner with their members, holds and voice copies, memberships as guest, family links in both directions) inside the deletion transaction, queue every voice object of the account for deletion from the private store, and the app SHALL wipe its local maps, hunts, play states, received snapshots, voice files, non-bundled packs and the share encryption key.

#### Scenario: Parent deletes the account
- **WHEN** the deletion runs for an account with maps, a share and a family link
- **THEN** no `pp_*` row references the account and its voice keys are in `pp_blob_deletions`

#### Scenario: Guest of a deleted owner
- **WHEN** an owner deletes their account while a guest holds an approved membership
- **THEN** the guest's next snapshot request answers 404 and the guest app deletes the hunt
