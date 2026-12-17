## ADDED Requirements
### Requirement: Map themes in content
`GET /momen/content` SHALL include live map themes and the event months, and its ETag SHALL change when they change.

#### Scenario: Theme published
- **WHEN** a year 3 map theme is published
- **THEN** the next content fetch returns it with a new ETag
