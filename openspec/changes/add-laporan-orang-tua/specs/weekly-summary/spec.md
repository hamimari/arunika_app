## ADDED Requirements
### Requirement: Sunday Weekly Summary
When `report_v1` is on, the backend SHALL send each parent with at least one child active in the week one push on Sunday from 19.00 Asia/Jakarta, covering all active children, titled "Ringkasan minggu ini", and SHALL record the send in `report_summary_log` before pushing so a retry or second instance never sends twice.

#### Scenario: Sunday evening
- **WHEN** the job runs at Sunday 19.05 WIB for a parent whose child played 42 minutes and found 9 objects
- **THEN** one push is sent with body "hamiz main 42 menit minggu ini dan menemukan 9 benda." and data `link_type: report`, the child id and the ISO week

#### Scenario: Job runs twice
- **WHEN** the job runs again 15 minutes later
- **THEN** no second push is sent to that parent

#### Scenario: Before 19.00
- **WHEN** the job runs at Sunday 18.59 WIB
- **THEN** nothing is sent

### Requirement: Summary Content Limits
The summary text SHALL name the child and contain at most two numbers, and SHALL never contain growth measurements, photos or danger details; several active children SHALL be summarised by name without numbers.

#### Scenario: Two children
- **WHEN** both children of a parent were active
- **THEN** the body is "Laporan belajar {nama1} dan {nama2} minggu ini sudah siap."

#### Scenario: Template check
- **WHEN** the test renders every summary template
- **THEN** none contains a growth, photo or danger word

### Requirement: Summary Opt-Out
Each parent SHALL be able to read and change `weekly_summary` through `GET` and `PATCH /notifications/preferences` (default on); a parent who turned it off SHALL get no summary and the log SHALL say `skipped_off`.

#### Scenario: Turned off
- **WHEN** a parent sets `weekly_summary: false` and Sunday 19.00 passes
- **THEN** no notification is stored or pushed and the log row is `skipped_off`
