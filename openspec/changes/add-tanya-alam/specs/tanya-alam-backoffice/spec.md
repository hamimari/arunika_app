## ADDED Requirements

### Requirement: Species library page
The backoffice SHALL list species with group, safety level, Kartu Koleksi link, photos in the last 7 days and status, with search and filters.

#### Scenario: Filter by status
- **WHEN** a writer filters by `in_review`
- **THEN** only species awaiting review SHALL be listed

### Requirement: Species editor with review
The editor SHALL edit every species field, generate audio from the text with "Buat audio" (name, safety, each fact) with a play button per clip, accept a manual audio URL instead, show stale clips, set look-alikes and the AR card link, show a live app preview for the chosen safety level and the template text children saw so far. Reviewers SHALL submit for approval; only approvers and admins SHALL approve; every change SHALL be logged.

#### Scenario: Submit and approve
- **WHEN** a reviewer submits a species and an approver approves it
- **THEN** its status SHALL become `live` with `reviewed_by` set

### Requirement: Writing queue
The writing queue SHALL list template-answered taxa, danger groups first then by count, and "Kurasi" SHALL create a draft species from a row and assign it to the current user.

#### Scenario: Kurasi
- **WHEN** a writer clicks "Kurasi" on a queue row
- **THEN** a draft species SHALL open in the editor with the scientific name filled

### Requirement: Quality and cost page
The page SHALL show, for a chosen period, photos per provider, confident share, "Bukan ini?" rate, cost per photo and per period, band mix and most-confused pairs.

#### Scenario: Cost per period
- **WHEN** an admin selects the last 7 days
- **THEN** the page SHALL show the summed `cost_eur` for those days

### Requirement: Settings and evaluations
Approvers and admins SHALL edit group templates (text and audio URLs), provider per group, the Pl@ntNet plan, thresholds per provider, daily limits, prices, cost alert amount, missions list and the kill switch. Admins SHALL upload a labelled test set, run it against chosen providers, and see metrics including dangerous missed, compared with the last run.

#### Scenario: Dangerous missed shown
- **WHEN** an evaluation run finishes
- **THEN** the result SHALL show the count of never-safe photos answered `ok` or `care`
