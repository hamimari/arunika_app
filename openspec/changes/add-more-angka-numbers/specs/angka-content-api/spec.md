## ADDED Requirements

### Requirement: Two-digit tracing is composed from digit guides
For a number from 10 to 99, `GET /learn/angka/numbers/:value` SHALL return
`tebalkan.parts` with the published guide of its tens digit and then of its
units digit, using the first digit's tracing settings. It SHALL return no
`tebalkan` when either digit has no published, enabled guide. The manifest SHALL
report tracing for a number under the same rule.

#### Scenario: A number from two guides
- **GIVEN** 2 and 3 have published tracing guides
- **WHEN** the card of 23 is requested
- **THEN** its parts are the guide of 2 and then the guide of 3

#### Scenario: Repeated digit
- **WHEN** the card of 11 is requested
- **THEN** its parts are the guide of 1 twice

#### Scenario: A digit is not ready
- **GIVEN** 3 has tracing turned off
- **WHEN** the card of 23 is requested
- **THEN** it has no `tebalkan`

### Requirement: Tracing is recorded per number
`POST /children/:id/angka/tracing/:digit/complete` SHALL accept a number from 0
to 99 and record that number only, when it is traceable and the caller can open
it. Existing records for both 1 and 0 SHALL also count as 10.

#### Scenario: Two numbers with the same digits
- **WHEN** 12 is recorded
- **THEN** 12 is done
- **AND** 1, 2 and 21 are not

#### Scenario: Locked number
- **GIVEN** 12 is not free and the user has no subscription
- **WHEN** 12 is completed
- **THEN** the answer is 402
