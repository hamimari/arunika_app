## REMOVED Requirements

### Requirement: Stage list
**Reason:** "Tahap" is removed from the app.
**Migration:** See "Level list by age".

### Requirement: Stage complete pop-up
**Reason:** Replaced by the age milestone pop-up.
**Migration:** See "Age milestone pop-up".

### Requirement: Pengaturan Angka
**Reason:** Parent configuration is removed for now.
**Migration:** The settings button and screen are removed; the starting age and Tebalkan follow the child's age.

## ADDED Requirements

### Requirement: Level list by age
Hitung Benda SHALL show "Disarankan untuk {child} ({age} th): mulai Level n" and one card per age group, "Usia n tahun · Level a–b" ("Usia 6 tahun ke atas" for 6):
- **The current group** is expanded, with its level rows.
- **Younger groups** are collapsed, with "Lebih mudah, boleh dimainkan", and expand on tap.
- There SHALL be no settings button.
- **Later locked groups** show "Selesaikan Level n untuk membuka".

Each level row SHALL show "Level n" (the level's admin name SHALL NOT be shown), three chips (the count range, the layout icon and label, "Pilih jawaban" or "Ketik angka"), a "Baru: …" line when `changes` is not empty, the stars, progress or a lock note, "Gratis" when `is_free`, and Main, Lanjut or Main lagi. The word "Tahap" SHALL NOT appear. An expanded group SHALL show the stars earned and possible, for subscribers and non-subscribers alike; there SHALL be no line counting free or paid levels.

#### Scenario: Five-year-old non-subscriber
- **WHEN** a 5-year-old's parent without Akses Premium opens Belajar Angka, and Level 7 is the only free age-5 level
- **THEN** the age-5 group is expanded, Level 7 shows "Gratis" and "Main", Levels 8–11 show "Akses Premium", and the age-6 group is locked

#### Scenario: What's new line
- **WHEN** Level 4 changes the layout from row to dice
- **THEN** its row shows "Baru: pola dadu"

### Requirement: Age milestone pop-up
When `complete` returns `age_group_completed: a`, the app SHALL show "{child} sudah bisa menghitung sampai {max}!", "Level untuk usia {next} sekarang terbuka.", "Mulai Level n" and "Nanti saja", where `max` is the highest `range.max` in group `a` and Level n is the first level of the next group.

#### Scenario: Finishing the age-4 levels
- **WHEN** the child finishes the last age-4 level for the first time
- **THEN** the pop-up says "sampai 5" and offers "Mulai Level 7", which opens Level 7

## MODIFIED Requirements

### Requirement: Number screen with Tebalkan
Kenal Angka SHALL show the tiles 0–10, with a done mark on traced digits and locks on non-free numbers for non-subscribers, plus the Tebalkan progress card ("n dari 10 rapi"). Tapping a number SHALL open the number screen: the numeral with "Dengar bunyi", then Tebalkan (no other tabs, no "Angka yang sudah rapi" panel):
- Tracing is offered only when tracing is enabled for the digit and the child's age reaches `min_age`; otherwise a note says why (too young, or no guide yet).
- Tebalkan SHALL use the tracing canvas, with "Ulangi" and "Selesai", no stars, mirrored traces accepted, and the wrong-direction hint shown instead of a failure unless direction is enforced.
- 10 SHALL show 1 and 0 side by side, traced as 1, then 0, with the finished 1 staying visible.
- Finishing SHALL record the digit and show "Rapi sekali!" without stars, with "Angka berikutnya" and "Tebalkan lagi".

#### Scenario: Too young for 7
- **WHEN** a 3-year-old opens 7, whose `min_age` is 4
- **THEN** Tebalkan isn't offered, and the note says it opens from age 4

### Requirement: Laporan Angka
The Tumbuh tab SHALL show a "Belajar" card linking to Laporan Angka when `belajar_angka` is on. The report SHALL show:
- "Sekarang di Level n (untuk usia a)", levels, stars and days played;
- "Ketepatan per jumlah", with Lancar (≥ 85), Hampir (60–84) or Perlu latihan (< 60) and a sentence naming the weakest counts;
- "Cara menjawab";
- "Tebalkan angka", with digits 0–9 and "Tidak dinilai…";
- a "Coba di rumah" tip.

#### Scenario: Weak counts sentence
- **WHEN** counts 4 and 5 are below 85%
- **THEN** the report says "{child} masih sering keliru menghitung 4 dan 5. Angka ini akan lebih sering muncul di soal berikutnya."
