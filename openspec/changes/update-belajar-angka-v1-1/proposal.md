## Why
In Belajar Angka v1, levels differ only in their number range: Hitung 1–5, 1–10 and 11–20. How hard counting is also depends on how the pictures are laid out, how the child answers, and whether other objects are mixed in. A 3-year-old who can't yet recognise the number pad hits a wall on Level 1.

Kenal Angka is recognition only. Belajar Huruf has had letter tracing since v1, so letters and numbers sit next to each other in the Belajar tab with only letters writable.

Sources (in `~/Downloads`, 30 Nov 2026):
- `02-belajar-angka-v1.1-decisions.md`;
- `Belajar Angka v1.1 — tahap dan level.html`, 22 boards: AlBelajar, AlMulai, AlSoal and its layout variants, the stage-complete pop-up, AlLapor, BOAlLevels, BOAlEditor, AlKenal, AlAngka (Kenali / Tebalkan), and BOAlTebal.

This change builds on `add-belajar-angka`, which is implemented but not yet archived.

## What Changes
**Level ladder (Hitung Benda)**
- **4 stages (Tahap), 16 levels.**
  - Inside a stage the range stays the same. Difficulty rises through the layout, then the answer method, then distractors.
  - Tahap 1 · Sampai 3 · L1–L2. Tahap 2 · Sampai 5 · L3–L6. Tahap 3 · 6–10 · L7–L11. Tahap 4 · 11–20 · L12–L16.
- **7 layouts:** Baris, Dadu, Dua baris (5 + the rest), Tersebar, Melingkar, Kotak sepuluh, and Campur (with distractor objects).
- **Two answer methods:**
  - **Pilih dari 3:** the options are answer − 1, answer and answer + 1 (1, 2, 3 when the answer is 1). A tap answers, and a tried number greys out. Used in L1–L4.
  - **Papan angka:** the v1 number pad. Used from L5.
- **Second wrong answer:** no pop-up. The objects are numbered aloud on screen, a result card says "Ada N apel!", and "Soal berikutnya" moves on. The question counts as finished.
  - **BREAKING (API):** v1 kept a question open until it was answered right.
- **Question order inside a level:**
  - the 3 easiest counts come first;
  - every count in the range appears at least once;
  - no count repeats back to back;
  - review questions from earlier stages are mixed in on some levels (Tahap 3: from 1–5; Tahap 4: from 1–10);
  - up to 3 of 10 questions are weighted towards the child's weak counts.
- **Starting stage:**
  - It comes from the child's age: 3 → Tahap 1, 4 → 2, 5 → 3, 6+ → 4, and no birth date → 1.
  - A parent can change it behind the parental gate, in the new **Pengaturan Angka** screen. Earlier stages stay open and are marked "Dilewati, tetap boleh dimainkan".
  - Later stages unlock when the previous stage is finished. A **"Tahap n selesai!"** pop-up offers "Mulai Tahap n+1".
- **Free sample:**
  - the first level of the child's starting stage, plus Kenal Angka 1–5.
  - **BREAKING:** the per-level "Gratis" toggle, `set-free` and `unset-free` are removed.
- **Prerequisites:** they become implicit, so each level opens after the previous level in stage order. The editor shows "Terbuka setelah" read-only.
- **Stars:**
  - the defaults are 10/8 for Pilih dari 3 and 9/7 for Papan angka;
  - "Percobaan sebelum jawaban ditunjukkan" defaults to 2.

**Parent report (Tumbuh › Belajar › Laporan Angka)**
- the current stage;
- levels done, stars and days played this week;
- first-try accuracy per count over 14 days, tagged Lancar (≥ 85), Hampir (60–84) or Perlu latihan (< 60);
- accuracy per answer method;
- which digits are "rapi" in Tebalkan, explicitly not scored;
- a "Coba di rumah" tip.

**Tebalkan angka (tracing)**
- Kenal Angka shows **0–10**; 0 is new and not free.
- A number opens on a screen with three tabs: **Kenali · Dengar · Tebalkan**.
  - Tebalkan reuses the Huruf tracing engine, with **no score, stars or levels**.
  - Mirror writing is accepted.
  - Stroke direction is guided ("Hampir! Yuk mulai dari titik 1 di atas"), not enforced, unless a per-digit "Wajib ikut arah" switch is on.
  - The tolerance is Longgar, Sedang or Ketat, and Longgar by default.
  - 10 is traced as 1, then 0.
- The tab is hidden below the digit's minimum age (4 by default) unless the parent turns it on in Pengaturan Angka.
- Tracing follows its number's lock, so free users trace 1–5. A paywall never appears mid-stroke.
- A completion pop-up appears without stars: "Rapi sekali!", "Angka berikutnya" and "Tebalkan lagi".
- **Out of scope:** the printable sheet.

**Backoffice**
- **BO-1:**
  - the levels table is grouped by stage;
  - the columns are Level, Nama, Rentang, Susunan, Cara menjawab, Pengecoh, Ulangan, Benar pertama (14 days), Status and Aksi;
  - each level is flagged "mudah" or "sulit" against its band: 70–90% for Pilih dari 3 and 60–85% for Papan angka.
- **BO-2:** the level editor adds the stage, answer method, 7 layouts with validation, distractors (on/off, a range, objects), the review count, "Mudah dulu", "Angka yang sering salah lebih sering muncul", and "Percobaan sebelum jawaban ditunjukkan". The preview renders the chosen layout and answer method.
- **BO-6:** "Atur tahap" edits each stage's name, range and suggested ages.
- **Kenal Angka:**
  - the list shows 0–20;
  - the number drawer gains a **Tebalkan** section: the stroke editor, enable, tolerance, mirror, "Wajib ikut arah", minimum age, and feedback text.

**Backend**
- `V71`:
  - `angka_stages` (4 rows);
  - `angka_child_settings` (starting stage and tracing override);
  - `angka_question_results` (one row per answered question, which feeds the weak counts, the report and BO-1);
  - `angka_tracing_progress`;
  - the number range becomes 0–20, with 0 "nol" seeded;
  - `angka_levels.is_free` is dropped;
  - existing levels are carried over (old L1 → L3, L2 → L7, L3 → L12), and the other 13 levels are seeded as drafts;
  - in-progress v1 sessions are abandoned.
- `angkagen` gets the new layouts, distractors, easy-first, review and weak-count rules. The golden fixture is regenerated, and the Dart port is updated to match.
- New endpoints:
  - `GET|PUT /children/:id/angka/settings`;
  - `GET /children/:id/angka/report`;
  - `POST /children/:id/angka/tracing/:digit/complete`;
  - `GET|PUT /admin/angka/stages`.
  - `GET /learn/angka/manifest` takes `child_id` and returns stages and per-child free and lock state.

## Impact
- Affected specs (deltas against `add-belajar-angka`):
  - `angka-question-generator`
  - `angka-sessions`
  - `angka-content-api`
  - `angka-content-admin`
  - `angka-backoffice`
  - `belajar-angka-screen`
- Affected code:
  - backend: `angkagen/`, `services/angka_*.go`, `handlers/*angka*`, `models/angka.go`, `routes/router.go`, `openapi.yaml` and `db/migrations/V71__*`;
  - app: `lib/core/angka/`, `lib/core/tracing/` (thresholds only), `lib/data/**/angka*` and `lib/presentation/screens/angka/`, plus a Belajar card in `screens/growth/`;
  - backoffice: `src/api/angka.ts`, `src/pages/angka/*`, and an optional single-case mode for `src/pages/huruf/StrokeEditor.tsx`.
- **Content work after deploy:** objects for the 13 new levels, then publishing them. Strokes for digits 0–9, then publishing them.
