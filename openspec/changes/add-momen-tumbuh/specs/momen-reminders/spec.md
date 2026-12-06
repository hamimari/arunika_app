## ADDED Requirements
### Requirement: Monthly and Birthday Reminders
While `momen_enabled` is on, the backend SHALL send, at or after 09.00 Asia/Jakarta, one push "{nama} genap {n} bulan hari ini!" on each month-day of a child aged 1 to 24 months (birth day clamped to the month's last day) and one birthday push per year for children aged 2 to 8 years, only to accounts with at least one trusted Momen device and only for children whose `reminders_on` is true, using the live reminder copy from `momen_content` and at most once per child, trigger and period.

#### Scenario: Month-day
- **WHEN** Nara was born on 19 Jun 2026 and it is 19 Nov 2026 09.15 WIB
- **THEN** her parent gets "Nara genap 5 bulan hari ini!" once, linking to the monthly photo

#### Scenario: Birth on the 31st
- **WHEN** a child was born on 31 Jan and the month is February
- **THEN** the reminder is sent on the last day of February

#### Scenario: After 24 months
- **WHEN** a child is 25 months old on its month-day
- **THEN** no monthly reminder is sent

#### Scenario: Reminders off
- **WHEN** the parent turned reminders off for that child
- **THEN** nothing is sent for that child

#### Scenario: Never used Momen
- **WHEN** an account has no trusted Momen device
- **THEN** no Momen reminder is sent to it

### Requirement: Letter Release
The backend SHALL mark a sealed letter released on its open date and send one push "Surat untuk {nama} siap dibuka" to the account.

#### Scenario: Open date
- **WHEN** a letter's `open_on` is today and it is after 09.00 WIB
- **THEN** `released_at` is set and one push is sent, never twice

### Requirement: Inactivity Nudge
The backend SHALL send "Ada cerita baru dari {nama} minggu ini?" for a child aged 0–36 months with no record written in 21 days, at most once per the reminder's `cap_days`.

#### Scenario: Cap
- **WHEN** a nudge was sent 10 days ago and the cap is 21 days
- **THEN** no nudge is sent

### Requirement: Tombstone Purge
The backend SHALL delete tombstoned records 30 days after deletion daily and raise the purge watermark to the highest purged `change_seq`.

#### Scenario: Old tombstone
- **WHEN** a record was deleted 31 days ago
- **THEN** the daily purge removes it and the watermark is at least its `change_seq`
