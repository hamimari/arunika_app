## ADDED Requirements
### Requirement: Peta Petualangan flags
The backend SHALL seed `peta_petualangan` and `pp_sharing` off; the app SHALL treat both as fail-closed. While `peta_petualangan` is off or unknown the app SHALL hide the Belajar card and make no `/pp` request, and every `/pp/*` route SHALL answer 403 `FEATURE_DISABLED`. While `pp_sharing` is off the app SHALL hide "Main bareng teman", "Bagikan", "Ajak teman main" and received hunts, and the sharing routes SHALL answer 403 `FEATURE_DISABLED`.

#### Scenario: Unknown flags
- **WHEN** the app has never fetched flags
- **THEN** no Peta Petualangan card or request exists

#### Scenario: Beta without sharing
- **WHEN** `peta_petualangan` is on and `pp_sharing` is off
- **THEN** drawing, hunts and play work and no sharing entry point is shown
