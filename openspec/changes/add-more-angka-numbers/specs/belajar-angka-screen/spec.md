## ADDED Requirements

### Requirement: Kenal Angka shows every published number
Kenal Angka SHALL show a tile for each published number, in order, including
numbers above 10.

#### Scenario: New number
- **GIVEN** 21 has been published
- **WHEN** the app refreshes its content
- **THEN** a tile for 21 appears after 20

### Requirement: Two-digit numbers are traced side by side
A number from 10 to 99 SHALL show both digits side by side, traced tens first,
with the finished digit staying visible.

#### Scenario: Tracing 23
- **WHEN** the child traces the 2 and then the 3
- **THEN** 23 is recorded as done

### Requirement: Done mark per number
A number SHALL show its done mark only when that number has been traced, and the
progress card SHALL count the traced numbers out of all traceable ones.

#### Scenario: Same digits, different number
- **GIVEN** the child has traced 12
- **THEN** 12 shows the done mark
- **AND** 1, 2 and 21 do not

### Requirement: Parent report lists traced numbers
The Angka report SHALL list the numbers the child has traced, including two-digit
numbers, and count them out of all traceable numbers.

#### Scenario: A two-digit number in the report
- **GIVEN** the child has traced 3 and 12
- **THEN** the report shows 3 and 12 as traced, and not 1 or 2
