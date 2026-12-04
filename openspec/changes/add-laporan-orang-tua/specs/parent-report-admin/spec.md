## ADDED Requirements
### Requirement: Weekly Tip Administration
The admin API SHALL let admins list, create and update report tips (`feature`, `rule`, optional letters or age group, text of 10–280 characters, optional child age band, status `draft|review|live`), SHALL reject placeholders not allowed for the rule with 422 `VALIDATION_FAILED`, SHALL require the publisher role to make a tip live, recording who reviewed it and when, and SHALL audit every change.

#### Scenario: Editor tries to publish
- **WHEN** an editor saves a tip with `status: live`
- **THEN** the API answers 403 `PUBLISHER_REQUIRED`

#### Scenario: Unknown placeholder
- **WHEN** a tip text contains `{tinggi}`
- **THEN** the API answers 422 with field `text`

#### Scenario: Publisher publishes
- **WHEN** a publisher sets a tip live
- **THEN** the tip is live with `reviewed_by` and `reviewed_at` set and an audit entry exists

### Requirement: Report Health
`GET /admin/report/health?days=7|30` SHALL return events received, late (over 24 hours) and rejected per day, Sunday summaries sent, skipped, failed and opened per week, and the number of parents who turned the summary off, with no child identifiers.

#### Scenario: Health summary
- **WHEN** an admin asks for 7 days
- **THEN** the response has `events[]`, `summaries[]`, `summary_off_users` and `summary_turned_off`

### Requirement: Support Report State
`GET /admin/users/:id/report-state` SHALL return, per child of that user numbered in creation order, the age, last activity time and this week's minutes, active days, objects found and Angka answers, and never names, photos, words or journal entries.

#### Scenario: Support lookup
- **WHEN** support opens a user with one child
- **THEN** the response lists "index 1" with numbers and contains no name field
