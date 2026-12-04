## ADDED Requirements
### Requirement: Tumbuh Segments
When `report_v1` is on the Tumbuh tab SHALL be shown and SHALL open on a "Belajar" segment; when `growth_tracking` is also on, a segmented control SHALL offer "Pertumbuhan · Belajar".

#### Scenario: Both features on
- **WHEN** both flags are on
- **THEN** Tumbuh shows "Pertumbuhan" and "Belajar" with "Belajar" selected

#### Scenario: Report off
- **WHEN** `report_v1` is off and `growth_tracking` is on
- **THEN** Tumbuh shows only the growth content, as before

### Requirement: Weekly Card
The Belajar segment SHALL show the week's card titled "Minggu ini · {tanggal}" with minutes and their change from last week, "hari aktif dari 7", the number of devices, the favourite feature, minutes per device ("Dimainkan di HP ini (16 mnt) dan Tablet (26 mnt)."), a "Diperbarui {jam}" stamp, and SHALL let the parent step back up to 11 earlier weeks.

#### Scenario: Previous week
- **WHEN** the parent taps "Minggu sebelumnya"
- **THEN** the card shows "Minggu lalu · {tanggal}" with that week's numbers

#### Scenario: Minutes not yet counted
- **WHEN** the child has no session events before this week
- **THEN** the card shows "Waktu main mulai dihitung {tanggal}." and no change from last week

### Requirement: Feature Cards
Below the weekly card the app SHALL show one card per feature returned by the server (Huruf, Angka) with tint, icon, headline ("7 dari 26 huruf lancar", "Menghitung sampai 10"), value, progress bar and one tip, "Belum dimainkan minggu ini" when not played this week, and "Saran tersedia di Akses Premium" where a free family's tip would be.

#### Scenario: Free family
- **WHEN** a free family opens Tumbuh › Belajar
- **THEN** every card shows its headline and "Saran tersedia di Akses Premium", and a banner offers Akses Premium through the parental gate

### Requirement: Huruf Detail Page
The app SHALL show one Huruf report page behind the parental gate, opened from the Huruf card and from the Huruf hub, with totals, the A–Z mastery grid (Lancar, Sedang belajar, Belum) whose letters show their words and confusions when tapped, PAUD goals, next week's tip and the Berburu Huruf settings; free families see the totals and an Akses Premium card.

#### Scenario: Tap a letter
- **WHEN** a premium parent taps B
- **THEN** the detail reads like "Huruf B: lancar. 3 benda ditemukan (bantal, bola, buku). 2 kata disusun sendiri. Pernah tertukar dengan D satu kali."

### Requirement: Angka Detail Page
The Angka card SHALL open Laporan Angka for the selected week, showing the header for everyone and, for Akses Premium, accuracy per count (Lancar, Hampir, Perlu latihan), answer methods, the Tebalkan line (digits "rapi" or "belum dicoba", never scored) and the server's "Coba di rumah" tip.

#### Scenario: Free Angka report
- **WHEN** a free parent opens Laporan Angka
- **THEN** the header is shown and the accuracy, Tebalkan and tip cards are replaced by an Akses Premium card

### Requirement: Beranda Weekly Card
Beranda SHALL show a "Minggu ini" card with objects found, active days and minutes for the current week and "Lihat perkembangan", which opens Tumbuh › Belajar, using the same data as the Tumbuh report.

#### Scenario: Open from Beranda
- **WHEN** the parent taps "Lihat perkembangan"
- **THEN** the Tumbuh tab opens on the Belajar segment for the current week

### Requirement: Play Time Tracking
While `report_v1` is on the app SHALL measure foreground time per Belajar feature (Huruf, Berburu Huruf, Angka, Dongeng, Kartu AR), drop segments under 5 seconds, split segments over an hour, queue events offline (up to 2,000) and upload them in batches of at most 200, sending no content, names or places.

#### Scenario: App goes to background
- **WHEN** the app is paused during Angka
- **THEN** the time stops counting and resumes when the app returns

#### Scenario: Offline play
- **WHEN** the child plays offline and the network returns
- **THEN** the queued events are uploaded and removed after the server accepts or rejects them

### Requirement: Summary Link And Switch
Tapping the Sunday summary push SHALL open Tumbuh › Belajar for that week and mark the notification read, and the Belajar segment SHALL offer a "Ringkasan setiap Minggu 19.00" switch that saves the parent's choice on the server.

#### Scenario: Tap the summary
- **WHEN** the parent taps a push with `link_type: report` and `week: 2026-W47`
- **THEN** Tumbuh › Belajar opens on week 2026-W47

### Requirement: Offline Report
The app SHALL cache the last loaded report per child and week and show it offline with "Diperbarui {tanggal}, {jam} · offline".

#### Scenario: No network
- **WHEN** the parent opens Tumbuh › Belajar offline after viewing it earlier
- **THEN** the cached report is shown with the offline stamp
