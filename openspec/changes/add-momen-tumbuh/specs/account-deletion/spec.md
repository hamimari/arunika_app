## ADDED Requirements
### Requirement: Delete Momen Data
Account deletion SHALL remove every Momen row of the parent and their children (devices, wrapped keys, recovery copy, records, letter locks, Drive link, child settings, usage events, reminder log), and the app SHALL tell the parent before deletion that photos in their Google Drive folder and on the phone are theirs and are not deleted by arunika.

#### Scenario: Parent deletes the account
- **WHEN** the deletion runs
- **THEN** no `momen_*` row references the deleted parent or their children

#### Scenario: Drive notice
- **WHEN** a parent with Drive connected opens account deletion
- **THEN** the confirmation mentions that the "arunika · Momen keluarga" folder stays in their Google Drive
