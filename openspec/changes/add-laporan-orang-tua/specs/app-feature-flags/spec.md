## ADDED Requirements
### Requirement: Laporan Orang Tua Flag
The backend SHALL seed the `report_v1` flag off, the app SHALL treat it as fail-closed (hiding Tumbuh › Belajar and the Beranda "Minggu ini" card and stopping play-time tracking while it is off or unknown), and the weekly summary job SHALL send nothing while it is off.

#### Scenario: Unknown flag
- **WHEN** the app has never fetched flags
- **THEN** Tumbuh › Belajar and the Beranda "Minggu ini" card are hidden and no play events are recorded
