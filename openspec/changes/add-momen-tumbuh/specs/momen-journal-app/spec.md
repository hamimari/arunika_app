## ADDED Requirements
### Requirement: Momen Segment in Tumbuh
When `momen_enabled` is on and the parent is signed in, Tumbuh SHALL show a Momen segment between Pertumbuhan and Belajar (only the segments whose features are on), and the Tumbuh tab SHALL be visible when any of growth tracking, the parent report or Momen is on.

#### Scenario: All three on
- **WHEN** `growth_tracking`, `report_v1` and `momen_enabled` are on
- **THEN** Tumbuh shows the segments Pertumbuhan · Momen · Belajar

#### Scenario: Only Momen on
- **WHEN** only `momen_enabled` is on
- **THEN** the Tumbuh tab is visible and shows the Momen timeline without segments

### Requirement: Moment Timeline
The timeline SHALL list the first child's moments from the local database, newest first, grouped by age month ("Bulan ke-5", subtitle with the date range and count; by age year after 24 months), each entry showing tag chip, date and age ("12 Nov · 4 bln 3 mgg"), title, note, author ("Ditulis Bunda") and cover photo (or "Foto terkunci" for locked moments); filters Semua, Milestone, Bulanan, Tradisi, Pengukuran; the monthly card "{nama} genap {n} bulan hari ini!" at the top during the 7 days after a month-day without a monthly photo; a "Surat untuk {nama}" entry; and the backup status footer. It SHALL work offline.

#### Scenario: Filter
- **WHEN** the parent picks "Milestone"
- **THEN** only Milestone moments are listed and the month headers stay

#### Scenario: Offline
- **WHEN** the phone has no connection
- **THEN** the timeline shows every local moment with its photos

#### Scenario: Photo only on another phone
- **WHEN** a moment synced from the Ayah phone has no local photo and no Drive copy is reachable
- **THEN** the entry shows the placeholder "Foto ada di HP Ayah"

### Requirement: Empty Timeline
With no moments the timeline SHALL show "Simpan momen pertama {nama}", the explanation copy, "Tambah momen", "Punya foto lama? Tambahkan dari galeri, tanggalnya ikut terbaca." and four moment ideas for the child's current age from the live content (bundled defaults when none).

#### Scenario: Ideas by age
- **WHEN** the child is 5 months old
- **THEN** the empty state shows "IDE MOMEN USIA 5 BULAN" with ideas whose age range contains 5 months

### Requirement: Add and Edit a Moment
"Tambah momen" SHALL let the parent add 1–5 photos (camera or gallery) or one video up to 30 seconds, pick the tag (Milestone, Momen bebas, MPASI pertama, Tradisi & acara, Foto bulanan, Pengukuran) with the tag's own fields (milestone name; event from the content list or "Acara lain"; first food with Suka / Biasa / Menolak), a title (required, max 80), an optional note (max 1,000), an optional voice note up to 1 minute, and the date defaulting to the first photo's capture date (else today) with the computed age; switches "Kunci momen ini" (off) and "Boleh dilihat {nama} nanti" (on); and "Simpan momen". Photos SHALL be stored on the phone only, re-encoded without EXIF. Edits SHALL keep the moment id.

#### Scenario: Date from photo
- **WHEN** the parent picks a gallery photo taken on 12 Nov 2026
- **THEN** the date shows "12 Nov 2026" and "Nara 4 bulan 3 minggu · dari tanggal foto"

#### Scenario: Too many photos
- **WHEN** the parent tries to add a sixth photo
- **THEN** the picker stops at five and says "Sampai 5 foto atau 1 video 30 detik."

#### Scenario: Long video
- **WHEN** the picked video is 45 seconds long
- **THEN** it is refused with "Video maksimal 30 detik"

#### Scenario: Date before birth
- **WHEN** the chosen date is before the child's birth date
- **THEN** saving is blocked with "Tanggal tidak boleh sebelum {nama} lahir"

#### Scenario: Lock without screen lock
- **WHEN** the phone has no screen lock
- **THEN** "Kunci momen ini" is disabled with "Aktifkan kunci layar HP untuk mengunci momen"

### Requirement: Moment Detail and Delete
The detail page SHALL show the photos, tag, date and age, title, note, voice note player, tag fields, the nearest measurement within 15 days ("Pengukuran terdekat, 28 Okt" with "Grafik"), the author and editor line ("Ditulis Bunda · diubah Ayah 13 Nov · boleh dilihat Nara nanti"), and "Bagikan kartu", "Ubah", "Hapus". A locked moment SHALL require device authentication before it opens. Deleting SHALL ask for confirmation with "Menghapus momen juga menghapus fotonya dari HP ini dan dari cadangan Google Drive keluarga." and remove the files from the phone and Drive.

#### Scenario: Locked moment
- **WHEN** the parent opens a locked moment and cancels authentication
- **THEN** the detail does not open

#### Scenario: Delete
- **WHEN** the parent confirms "Hapus"
- **THEN** the moment disappears from the timeline, its local files are deleted, and its Drive files are deleted on the next sync

### Requirement: Quick-Save Prompt
After a growth measurement is saved, the app SHALL show the quick-save sheet ("Pengukuran tersimpan", "Mau tambah foto {nama} hari ini? Fotonya muncul saat titik ini diketuk di grafik.", "Ambil foto", "Dari galeri", "Tidak, terima kasih"), at most one quick-save sheet per app session and never again for the same event; a moment saved from it SHALL carry the measurement id, and tapping that point on the growth chart SHALL open the moment.

#### Scenario: Second measurement in one session
- **WHEN** the parent saves two measurements in one session
- **THEN** the sheet appears only after the first

#### Scenario: Chart point with a photo
- **WHEN** the parent taps a chart point whose measurement has a moment
- **THEN** the moment detail opens

### Requirement: Monthly Photo
The monthly photo flow SHALL open the camera with last month's monthly photo as an overlay at 40% (adjustable 0–100%), the guide "Samakan dengan garis bulan lalu", stickers Angka, Bulan, Polos, Teks, and after the shot the month strip, the last two months side by side with weight and height from the nearest measurements, a "Bulan ini {nama}…" line, "Simpan & buat kartu bulan ke-{n}" and "Simpan saja".

#### Scenario: No previous month
- **WHEN** there is no monthly photo for the previous month
- **THEN** the camera opens without an overlay and the slider is hidden

### Requirement: Letters for the Child
"Surat untuk {nama}" SHALL list letters as envelopes (title, author and written date, "Dibuka {tanggal} · {n} bulan lagi") and let a parent write a letter with optional photo and voice, choose when it opens (1, 5 or 17 years on the child's birthday, or a date after today) and "Segel surat". Before the open date only devices with the writer's author label SHALL read or edit it; others see the envelope. On the open date the letter unlocks for every device.

#### Scenario: Envelope for the other parent
- **WHEN** an Ayah device opens a letter Bunda sealed until 19 Jun 2031
- **THEN** it shows the envelope, author and open date, and no text

#### Scenario: Open date reached
- **WHEN** the open date has come and the push arrives
- **THEN** both devices can read the letter

### Requirement: Momen Push Links
A push with `link_type: momen` SHALL open Tumbuh on the Momen segment and then the target screen (`monthly` → monthly photo, `letters` → letters, `storage` → storage, `timeline` → nothing more).

#### Scenario: Monthly push
- **WHEN** the parent taps "Nara genap 5 bulan hari ini!"
- **THEN** the app opens Tumbuh › Momen and the monthly camera
