## ADDED Requirements

### Requirement: Stage list
Hitung Benda SHALL show "{child} mulai dari Tahap n · disarankan untuk usia x tahun" and one card per stage, with the range badge, "Tahap n · k level" and the stage name:
- **The current stage** is expanded, with its level rows. Each row shows "Level n · Pilih jawaban/Ketik angka", the name, the stars, progress or a lock note, "Gratis", and Main, Lanjut or Main lagi.
- **Earlier stages** are collapsed, with "Dilewati, tetap boleh dimainkan", and expand on tap.
- **Later locked stages** show "Selesaikan Tahap n untuk membuka".

The expanded stage SHALL show "x dari y bintang", or for non-subscribers "1 level gratis · sisanya Akses Premium". A settings button in the header SHALL open Pengaturan Angka behind the parental gate.

#### Scenario: Four-year-old non-subscriber
- **WHEN** a 4-year-old's parent without Akses Premium opens Belajar Angka
- **THEN** Tahap 2 is expanded, Level 3 is "Gratis" with "Main", Levels 4–6 show "Akses Premium", and Tahap 3 and 4 are locked

### Requirement: Pick-from-3 answering
On `pick3` levels, the question screen SHALL show three large number buttons in place of the pad. A tap SHALL answer immediately. A tried wrong number SHALL turn grey and stay disabled, with its label "Angka n, sudah dicoba".

#### Scenario: First wrong tap
- **WHEN** the child taps 5 for 4 apples
- **THEN** the retry pop-up shows, and after "Coba lagi" the 5 button is greyed out

### Requirement: Reveal after the last wrong try
When a question reaches `max_wrong_tries`, the screen SHALL show no pop-up. It SHALL:
- number the target pictures one by one with the count audio;
- dim the distractors;
- show "Ada N {benda}!" with "Kita hitung bersama: 1, 2, 3… N";
- show "Soal berikutnya".

#### Scenario: Second wrong answer
- **WHEN** the child answers wrong twice on a level with two tries
- **THEN** the apples are counted aloud and "Ada 4 apel!" appears, followed by the next question

### Requirement: Layout rendering
The question screen SHALL draw the pictures at the generated positions for every layout. It SHALL draw empty ten-frame cells for `ten_frame`. For `mixed`, it SHALL draw the distractor pictures, which can't be tapped for numbering.

#### Scenario: Mixed level
- **WHEN** a question counts 7 apples among 3 bananas
- **THEN** tapping a banana does nothing, and tapping apples numbers them 1 to 7

### Requirement: Stage complete pop-up
When `complete` returns `stage_completed: n`, the app SHALL show "Tahap n selesai!", "Kamu sudah bisa menghitung sampai {max}. Tahap n+1 sekarang terbuka!", "Mulai Tahap n+1" and "Nanti saja".

#### Scenario: Finishing Tahap 2
- **WHEN** the child finishes Level 6 for the first time
- **THEN** the pop-up offers "Mulai Tahap 3", which opens Level 7

### Requirement: Pengaturan Angka
The parent settings screen ("Untuk orang tua · Belajar Angka", "Pengaturan Angka") SHALL contain:
- "Mulai dari tahap mana?", with a note naming the child's age;
- a radio list of the 4 stages, with ages and level counts, and "Disarankan" on the age-derived one;
- a "Tebalkan angka" switch;
- the info line "Tahap 1–2 memakai pilihan 3 angka. Mulai Level 5, anak mengetik di papan angka.";
- "Simpan".

#### Scenario: Change stage
- **WHEN** the parent picks Tahap 3 and taps Simpan
- **THEN** Belajar Angka expands Tahap 3, and Tahap 1–2 show as skipped

### Requirement: Number screen with Tebalkan
Kenal Angka SHALL show the tiles 0–10, with a done mark on traced digits and locks on 0 and 6–10 for non-subscribers, plus the Tebalkan progress card ("n dari 10 rapi"). Tapping a number SHALL open the number screen: the numeral with "Dengar bunyi", then Tebalkan (no other tabs, no "Angka yang sudah rapi" panel):
- Tracing is offered only when tracing is enabled for the digit, and the child's age reaches `min_age` or the parent turned tracing on; otherwise a note says why (too young, turned off in Pengaturan Angka, or no guide yet).
- Tebalkan SHALL use the tracing canvas, with "Ulangi" and "Selesai", no stars, mirrored traces accepted, and the wrong-direction hint shown instead of a failure unless direction is enforced.
- 10 SHALL show 1 and 0 side by side, traced as 1, then 0, with the finished 1 staying visible.
- Finishing SHALL record the digit and show "Rapi sekali!" without stars, with "Angka berikutnya" and "Tebalkan lagi".

#### Scenario: Trace 7
- **WHEN** a 5-year-old traces both strokes of 7
- **THEN** the pop-up "Rapi sekali!" shows without stars, and 7 is marked rapi on the grid

### Requirement: Laporan Angka
The Tumbuh tab SHALL show a "Belajar" card linking to Laporan Angka when `belajar_angka` is on. The report SHALL show:
- the current stage, levels, stars and days played;
- "Ketepatan per jumlah", with Lancar (≥ 85), Hampir (60–84) or Perlu latihan (< 60) and a sentence naming the weakest counts;
- "Cara menjawab";
- "Tebalkan angka", with digits 0–9 and "Tidak dinilai…";
- a "Coba di rumah" tip.

#### Scenario: Weak counts sentence
- **WHEN** counts 4 and 5 are below 85%
- **THEN** the report says "{child} masih sering keliru menghitung 4 dan 5. Angka ini akan lebih sering muncul di soal berikutnya."
