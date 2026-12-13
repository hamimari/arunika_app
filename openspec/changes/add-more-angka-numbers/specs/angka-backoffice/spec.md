## ADDED Requirements

### Requirement: Adding a number
An admin SHALL be able to add a Kenal Angka number that does not exist yet, up
to 99. It SHALL start as an unpublished, not free draft, be recorded in the
audit log, and follow the same publish rules as the other numbers.

#### Scenario: Adding 23
- **WHEN** the admin adds 23
- **THEN** 23 appears in the list as a draft and is not shown in the app

#### Scenario: Number out of range or already there
- **WHEN** the admin adds 100, or a number that exists
- **THEN** it is refused with the reason

### Requirement: Two-digit numbers need no drawing
For a number from 10 to 99 the backoffice SHALL offer no drawing tool and SHALL
show which digits it is traced from, naming any digit that is not ready.

#### Scenario: Digit not ready
- **GIVEN** 3 has no published tracing guide
- **WHEN** the admin opens 23
- **THEN** it says that the guide of 3 is needed
