## ADDED Requirements
### Requirement: Momen Tumbuh Flag
The backend SHALL seed the `momen_enabled` flag off; the app SHALL treat it as fail-closed, hiding the Momen segment, the measurement quick-save sheet, the chart photo markers, the Profil storage entry and Momen push routing, and running no Momen sync while it is off or unknown; Momen reminder jobs SHALL send nothing while it is off.

#### Scenario: Unknown flag
- **WHEN** the app has never fetched flags
- **THEN** no Momen UI is shown and no Momen request is made

#### Scenario: Flag turned off
- **WHEN** the flag is switched off while the app runs
- **THEN** the Momen segment disappears and local moments stay on the phone
