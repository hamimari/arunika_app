## ADDED Requirements
### Requirement: Delete Parent Report Data
Account deletion SHALL remove the children's play events and the parent's notification preferences and weekly summary log rows.

#### Scenario: Parent deletes the account
- **WHEN** the deletion runs
- **THEN** no `play_events`, `notification_preferences` or `report_summary_log` row references the deleted parent or their children
