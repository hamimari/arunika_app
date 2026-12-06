## ADDED Requirements
### Requirement: Share Card Builder
"Bagikan kartu" SHALL offer destinations WhatsApp, Instagram / TikTok and Lainnya, shapes Persegi (Chat), 4:5 (Feed) and 9:16 (Story, TikTok) defaulting to Persegi for WhatsApp and Lainnya and 9:16 for Instagram / TikTok, the switches "Tampilkan nama panggilan" (on; off prints "Si kecil") and "Tampilkan berat dan tinggi" (off), and the themes from content; the card SHALL show the cover photo, "{nama} · {n} bulan", the moment title and "dibuat dengan arunika", and SHALL never print the full name, birth date or location.

#### Scenario: Nickname off
- **WHEN** the parent turns off "Tampilkan nama panggilan"
- **THEN** the card reads "Si kecil · 5 bulan"

#### Scenario: Locked moment
- **WHEN** a moment is locked
- **THEN** it has no "Bagikan kartu" action

### Requirement: Premium Themes
Free accounts SHALL use the free themes (Krem, Langit, Tradisi, Ulang tahun); themes marked Premium (Malam, Kebun) SHALL show a lock and open the Akses Premium flow when tapped; Akses Premium accounts SHALL use every theme.

#### Scenario: Free parent taps Malam
- **WHEN** a parent without Akses Premium taps the Malam theme
- **THEN** the theme stays unselected and the Premium prompt opens

### Requirement: Public Sharing Check
Before sharing to Instagram / TikTok or Lainnya, unless turned off in the child's Momen settings, the app SHALL show "Cek dulu sebelum ke publik" with the automatic items (location and camera info removed, no full name and birth date, no weight and height unless chosen) and three checkboxes ("{nama} berpakaian lengkap", "Tidak terlihat seragam, nama sekolah, atau alamat rumah", "Tidak ada wajah anak lain tanpa izin orang tuanya"); "Lanjut, buka menu bagikan" SHALL stay disabled until all three are ticked.

#### Scenario: Two of three ticked
- **WHEN** only two items are ticked
- **THEN** the continue button is disabled

#### Scenario: WhatsApp
- **WHEN** the destination is WhatsApp
- **THEN** no check is shown

### Requirement: Hand-off Without Copies
The card SHALL be rendered on the phone at 1080×1080, 1080×1350 or 1080×1920 pixels, written as a JPEG with no EXIF, GPS or device data to a temporary file, handed to the OS share sheet (or saved with "Simpan ke galeri saja"), and the temporary file deleted afterwards; arunika SHALL keep no copy and post nothing.

#### Scenario: Metadata
- **WHEN** a shared card file is decoded
- **THEN** it has no EXIF data and its size matches the chosen shape

#### Scenario: Save to gallery
- **WHEN** the parent taps "Simpan ke galeri saja"
- **THEN** the card is added to the gallery and the share sheet does not open
