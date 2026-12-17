## ADDED Requirements
### Requirement: Map theme content
The admin API SHALL manage `map_theme` content with a year from 1 to 8, colours, a landmark label and https image URLs, publishable by the same role as other Momen content. Events SHALL accept an optional month used to place a flag.

#### Scenario: Year out of range
- **WHEN** an admin saves a map theme with year 9
- **THEN** the API rejects it with a validation error
