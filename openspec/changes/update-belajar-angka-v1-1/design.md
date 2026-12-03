## Context
v1 (`add-belajar-angka`) generates the questions on the device and on the server from a level version, a seed and an object snapshot, using `angkagen` (Go) and `lib/core/angka` (Dart), pinned together by a golden fixture. The server scores the tries; the app never sends correctness. Access is per item (`is_free` or premium). Level prerequisites are explicit.

v1.1 keeps that architecture and changes what goes into the generator and around it.

## Goals / Non-Goals
- **Goals:**
  - the 4-stage, 16-level ladder with 7 layouts, two answer methods, review questions, distractors and weak-count weighting;
  - a starting stage from age, with a parent override;
  - free access derived from the starting stage;
  - the parent report;
  - BO-1, BO-2 and BO-6;
  - Tebalkan angka 0–10.
- **Non-Goals:**
  - the printable sheet;
  - an educator review of ages;
  - multi-child;
  - offline play;
  - per-level free toggles;
  - a per-number level ("one level per number" was rejected).

## Decisions

### D1. Stages
- **`angka_stages`:** `no smallint PK (1..4)`, `name`, `range_min`, `range_max`, `age_from`, `age_to`, `updated_by` and `updated_at`.
  - Seeded with: Sampai 3 (1–3, ages 3–3), Sampai 5 (1–5, ages 3–4), 6 sampai 10 (6–10, ages 4–5) and 11 sampai 20 (11–20, ages 5–6).
  - Edited directly by a publisher, with an audit entry, and no draft. Stages only label and group the levels.
- **A level's stage is in its content** (`stage`), so it is versioned with the rest. The app groups levels by their published stage, then by `sort_order`.
- **The starting stage** is `angka_child_settings.start_stage` when set, else derived from age at the time of the request: age < 4 → 1, 4 → 2, 5 → 3, ≥ 6 → 4. A missing date of birth (zero) → 1.
  - The stage marked "Disarankan" on the settings screen is the age-derived one.

### D2. Unlocking and free access
- **Ordering:** visible levels sorted by `(stage, sort_order)`.
- **A level is playable for a child when it is visible and accessible, and one of these holds:**
  - its stage is earlier than the start stage ("Dilewati, tetap boleh dimainkan");
  - it is the first visible level of the start stage;
  - the previous visible level is completed by the child.
- `prerequisite_id` is no longer read or validated. Old versions that carry it are ignored.
- **Free access:** the first visible level of the child's start stage, plus numbers with `is_free`.
  - The level endpoint (`GET /learn/angka/levels/:id`), which has no child, treats the first level of every stage as free.
  - It only exposes settings, and sessions are what the server enforces.
- **Risk:** a parent can change the stage to try another free level. Accepted, because each change is behind the parental gate, and the free level is a sample.
- **Stage complete:** `complete` returns `stage_completed: n` the first time the completion unlocks the first level of stage n+1. That happens when the completed level is the last visible level of stage n and n+1 exists. The app shows the "Tahap n selesai!" pop-up.

### D3. Level content (new fields; all JSON snake_case)
```json
{ "name":"Tersebar", "stage":2, "range":{"min":1,"max":5}, "question_count":10,
  "answer_mode":"pad", "layout":"scatter",
  "distractors":{"enabled":false,"min":2,"max":3,"object_ids":[]},
  "review":{"count":0,"min":0,"max":0},
  "easy_first":true, "weak_weighting":true, "max_wrong_tries":2,
  "object_ids":["…"], "stars":{"three":9,"two":7}, "feedback":{…} }
```
- **`answer_mode`** is `pick3` or `pad`. Missing (old versions) means `pad`.
- **`layout`** is `row`, `dice`, `two_rows`, `scatter`, `circle`, `ten_frame` or `mixed`. The v1 values `rows` and `scatter` are read as `row` and `scatter`.
- **`review.min` and `review.max`** are filled by the server on save from the level's stage: `1 … stage.range_min − 1`. With a count of 0, both are 0.
- **`max_wrong_tries`:** missing or 0 (v1 versions) means unlimited, which is the v1 behaviour.

**Publish validation (422 field paths):**
- `stage` is 1–4.
- `dice`: `range.max ≤ 6`.
- `row` and `circle`: `range.max ≤ 10`.
- `two_rows` and `ten_frame`: `range.max ≤ 20`.
- `scatter`: `range.max ≤ 15`.
- `mixed`: `range.max ≤ 20`.
  - It requires `distractors.enabled`, with `1 ≤ min ≤ max ≤ 5`, and `range.max + distractors.max ≤ 25` (so L16 "Juara Hitung" fits: 11–20 with 4–5 distractors);
  - at least one distractor object, published, and not one of `object_ids`.
- `distractors.enabled` is allowed only with `mixed`.
- `review.count` is at most `MaxReview(question_count) = min(5, (question_count − 3) / 2)`, so every review question has a main question between it and the next. It needs a range below the stage (`NO_EARLIER_RANGE` otherwise).
- `pick3`: `range.max ≤ 19`, so that answer + 1 ≤ 20.
- `max_wrong_tries` is 1–5.
- `1 ≤ stars.two ≤ stars.three ≤ question_count`, as before.

### D4. Generator (`angkagen` and its Dart port; integer-only, fixed PRNG order)
- **Area:** 320 × 240 (it was 320 × 180), so the app's taller panel is filled.
- **Inputs:** the content above, `object_ids` and `distractor_ids` (the session snapshots), `weak []int` (the session snapshot) and `seed`.
- **Counts:**
  1. `main = question_count − review.count`.
  2. Build the v1 bag over `range` for `main` questions: full copies plus a shuffled remainder, then shuffled. This uses the PRNG.
  3. **Weak weighting**, when it is on and `weak` is not empty:
     - up to `ceil(3 × main / 10)` replacements, each taking the next weak count in order, cycled;
     - each replaces, from the end of the bag, a value that still appears more than once and isn't weak, so every count keeps at least one appearance;
     - it stops when no such value is left, or before a weak count would fill more than half the bag (which would force repeats). This uses no PRNG.
  4. **Easy first**, when it is on:
     - three values move to the front: each step takes the smallest remaining value that differs from the one before it (the smallest overall when none does), earliest first on ties. The rest keep their shuffled order. So 1–3 starts 1, 2, 1, not 1, 1, 1;
     - then `spreadRepeats` runs over the whole list. It keeps the front as far as the no-repeat rule allows.
     - When it is off, `spreadRepeats` runs as in v1.
  5. **Review:**
     - draw `review.count` counts from a shuffled bag over `review.min … review.max`, the same bag rule (PRNG), then spread repeats;
     - review k (0-based) goes before main question `3 + (k + 1) × (main − 3) / (review.count + 1)` in integer arithmetic, at least one after the previous review's, clamped to `main`.
     - Review ranges sit below `range.min`, so an insertion can't create a back-to-back repeat.
- **Per question, in order:**
  1. **The target object:** as in v1, using the PRNG.
  2. **When `mixed`:**
     - `d = min + intn(max − min + 1)` distractors;
     - one distractor object, `intn(len)`.
  3. **Positions** by layout. The picture size comes from the total picture count `t` (`n + d`): ≤ 3 → 64, ≤ 5 → 56, ≤ 10 → 44, ≤ 15 → 34, else 28.
     - **`row`:** n ≤ 5 is one centred row; otherwise two rows of `ceil(n/2)` and `floor(n/2)`. Gap 12.
     - **`dice`:** pips on a 3 × 3 grid with a fixed pattern per n (1–6). The cell step is `size + 16`, and the grid is centred.
     - **`two_rows`:**
       - n ≤ 10: 5 on top and the rest below;
       - n > 10: 10 on top as 5 + 5, and the rest below as 5 + the rest.
       - The extra gap between groups of 5 is `size / 2`.
       - The rows are left-aligned within a centred block, so the "5 and the rest" stays visible.
     - **`circle`:**
       - n points on a circle of radius `min(W, H) / 2 − size / 2 − 8`, starting at the top and going clockwise;
       - the angle index is `(k × 72 + n / 2) / n` in 5° steps, looked up in an integer cosine table `COS5[0..18] × 1000` with quadrant symmetry;
       - the same table is in both languages.
     - **`ten_frame`:**
       - two frames of 2 × 5 cells, stacked, with a cell side of 40 and a gap of 4 within and 16 between frames;
       - filled row by row, frame 1 then frame 2;
       - the question also returns the 20 cell centres (`cells`) so the app can draw the empty frames.
     - **`scatter` and `mixed`:**
       - v1 dart throwing over `t` pictures;
       - on failure, a jittered grid: `cols = t ≤ 6 ? 3 : t ≤ 12 ? 4 : 5`, the slot order is shuffled by the PRNG, and each centre gets `intn(jitter)` offsets inside its cell;
       - for `mixed`, which of the `t` positions are distractors is a PRNG shuffle of indices, with the first `d` being the distractors.
- **Output per question:** `{count, object_id, size, layout, points, distractor_id, distractor_points, cells, review}`.
  - `review` is true for review questions, for analytics.
- **Pick-3 options** are computed by the app and the server from the count, with no PRNG: `[c−1, c, c+1]`, and `[1, 2, 3]` when `c = 1`.
- The golden fixture (`testdata/generator_golden.json`, copied into `test/fixtures/`) is regenerated with cases covering every layout, review, weak and easy-first combination.

### D5. Sessions and results
- **The session snapshot** gains `weak_counts jsonb` and `distractor_ids jsonb`.
  - **Weak counts at start:** the counts in the level's range whose first-try accuracy over the last 14 days is below 85%, with at least 2 attempts, sorted by accuracy ascending and then by count. At most 3.
- **`questionFinished`:** a correct try, or `max_wrong_tries` wrong tries when it is > 0.
  - The server rejects tries after the question is finished (`422 INVALID_TRY`).
- **`angka_question_results`:**
  - columns: `session_id`, `q`, `child_id`, `level_id`, `count`, `answer_mode`, `first_correct`, `review` and `answered_at`, with `PK (session_id, q)`;
  - written when a question's first try is recorded;
  - feeds the weak counts, the report and BO-1.
  - BO-1 accuracy is `first_correct` over the rows in the last 14 days per level, `NULL` below 20 answers.
- **The complete response** adds `stage_completed`. Stars, unlocks and idempotency are as in v1.
  - `unlocked_level_ids` is computed from D2 order: the next visible level, when it wasn't playable before.

### D6. Settings, report and tracing API
- **`GET /children/:id/angka/settings`** returns `{start_stage, recommended_stage, start_stage_set, tracing_enabled}`.
  - `tracing_enabled` is `null` when the parent hasn't chosen, which means following the minimum age.
- **`PUT /children/:id/angka/settings`** takes `{start_stage?, tracing_enabled?}`.
- **`GET /learn/angka/manifest?child_id=`:**
  - It adds `stages[{no, name, range, age_from, age_to}]`, `start_stage` and `tracing_enabled`.
  - Each level adds `stage`, `answer_mode`, `layout`, `playable` and `free`.
  - Each number adds `tracing: {enabled, min_age}`.
  - Without `child_id` it uses stage 1 and no progress.
  - The ETag covers the whole body.
- **`GET /children/:id/angka/report`:**
  - `stage`, `stage_levels_done`, `stage_levels_total`, `stage_stars` and `stage_stars_max`;
  - `days_played_week`, the distinct days with an answered question in the last 7 days;
  - `per_count[{count, attempts, first_correct_pct}]` for the counts in the current stage's range over 14 days;
  - `per_mode[{mode, pct, levels: [n…]}]`;
  - `tracing_done: [digits]`.
  - The app writes the "Coba di rumah" tip from the weakest count. It is not stored.
- **`POST /children/:id/angka/tracing/:digit/complete`** (digit 0–9):
  - upserts `angka_tracing_progress(child_id, digit, completed_at)`;
  - needs the digit's number to be accessible, so free users get 1–5.
- **`GET /learn/angka/numbers/:value`** adds `tebalkan: {enabled, strokes[{order,label,path}], tolerance, mirror_ok, enforce_direction, min_age, feedback{title, wrong_direction, body}}`.
  - For 10, the strokes come from 1 and 0, served as `parts: [{digit:1, strokes}, {digit:0, strokes}]`, with the tracing settings of 1.

### D7. Number content (Tebalkan)
- **`angka_numbers`** allows 0–20; V71 seeds 0 "nol", not free.
- **The number content** gains:
  ```json
  "tebalkan":{"enabled":false,"strokes":[],"tolerance":"loose",
    "mirror_ok":true,"enforce_direction":false,"min_age":4,
    "feedback":{"title":"Rapi sekali!","wrong_direction":"Hampir! Yuk mulai dari titik 1 di atas.",
                "body":"Angka {n} sudah kamu tebalkan sendiri. Besok coba angka {next}, ya."}}
  ```
  - Only 0–9 can enable it.
- **Publish validation:**
  - with `enabled`, 1–6 strokes, ordered 1..n, each a valid path on the 300 grid (the Huruf rule);
  - `tolerance` is `loose`, `medium` or `strict`;
  - `min_age` is 2–7;
  - the feedback text is 1–80 characters, and the body 1–160.
- **App thresholds:**
  - `loose` = radius 30, accuracy 0.75 and coverage 0.75;
  - `medium` = the Huruf defaults;
  - `strict` = radius 16, accuracy 0.9 and coverage 0.85.
  - `TracingThresholds` gains `enforceDirection` (default true) and `acceptMirror` (default false).
    - When `enforceDirection` is false, a backwards stroke passes, and the canvas shows the wrong-direction hint once.
    - When `acceptMirror` is true, an attempt that fails is evaluated again against the horizontally mirrored guide, and passes if that passes.

### D8. Migration (`V71`)
1. Create the new tables, seed the stages, and widen the number check to 0–20; seed 0.
2. Map the existing levels, by `sort_order`, to positions:
   - the first three become L3, L7 and L12;
   - any further levels are appended to stage 4.
   - The draft and every version content get `stage`, `answer_mode: "pad"`, the layout mapped, `max_wrong_tries: 0` (versions; v1 behaviour kept) and the defaults for the other fields.
   - The draft is also set to the new design's settings for that position: L3 Berjajar row pick3 10/8, L7 Berjajar sampai 10 row pad 2 review, and L12 Sepuluh dan lagi ten_frame 11–15 with 2 review, `max_wrong_tries: 2`. It shows "Ada perubahan" until republished.
3. Seed the other 13 levels as drafts, without objects, at their positions, with the design's names and settings.
4. Re-number `sort_order` 1–16 (then any extra).
5. Set every in-progress session to `abandoned` and clear `current_session_id`.
6. Set `start_stage` for children with progress: the stage of the furthest completed carried-over level.
7. Drop `angka_levels.is_free` and the free index.

Progress rows keep their level ids, so stars carry over.

### D9. App
- **The Belajar Angka screen** follows AlBelajar:
  - the header has a settings button, which opens Pengaturan Angka behind the parental gate;
  - the Kenal Angka card shows a grid of 0–10;
  - "Hitung Benda" shows "{child} mulai dari Tahap n · disarankan untuk usia x tahun";
  - each stage is a card: open (the current stage, expanded with its level rows), skipped (collapsed, "Dilewati, tetap boleh dimainkan", expands on tap), or locked ("Selesaikan Tahap n untuk membuka").
  - Level rows show "Level n · Pilih jawaban/Ketik angka", the name, stars or progress or a lock note, "Gratis", and Main / Lanjut / Main lagi.
- **The question screen** renders the layout from the generator output:
  - empty ten-frame cells; distractor pictures in the same area, which can't be tapped for numbering;
  - Pilih dari 3: three big buttons, where a tried one is greyed and disabled;
  - Papan: v1.
  - **First wrong:** the existing retry pop-up.
  - **Second wrong** (`max_wrong_tries` reached): the targets are numbered one by one with count audio, distractors dim, the "Ada N {benda}!" card is shown, and "Soal berikutnya".
- **The number screen:**
  - the header has "Angka n" and a next chip;
  - tabs Kenali ✓ · Dengar ✓ · Tebalkan;
  - the numeral with "Dengar bunyi" and the word;
  - **Kenali:** "Ada n {benda}" with the objects numbered, "Hitung lagi" and "Tebalkan";
  - **Tebalkan:** the TracingCanvas with "Tebalkan angka n" and "Ikuti titik dan panah", a hint line, "Ulangi" and "Selesai";
  - "Angka yang sudah rapi": chips for 0–9.
  - The Dengar tab plays the number and counts aloud, which is v1's speaker.
- **Pengaturan Angka:** the stage radio list with "Disarankan", the Tebalkan switch, an info line, and Simpan.
- **Laporan Angka** (the AlLapor layout) opens from a new "Belajar" card on the Tumbuh tab, when the `belajar_angka` flag is on and there is a child.

## Risks / Trade-offs
- **The generator rewrite breaks parity with v1 sessions.** *Mitigation:* the migration abandons in-progress sessions, and old versions keep generating with the new code. Only their counts matter for scoring, and they aren't regenerated once completed.
- **Weak counts make generation depend on the child's history.** *Mitigation:* they are snapshotted in the session, like the objects.
- **The free level can move with the starting stage.** It is accepted; see D2.
- **The circle layout's 5° steps** make 7, 11 and 13 points slightly uneven, by at most 2.5°, which is invisible at these sizes.

- **The starting stage has no published level:** the nearest later stage with levels is used, else the nearest earlier one. So the free level always exists while any level is published.
- **Children with v1 progress** get `start_stage` = the stage of the furthest level they have a progress row on.

## Delivery
Approved 30 Nov 2026 to build in two passes:
1. The ladder (stages, levels, generator, sessions, settings, report, BO-1/2/6). Done.
2. Tebalkan angka (number 0, tracing content, number screen tabs, tracing progress, the backoffice stroke editor). Done, in `V72`: the number check widens to 0–20, 0 "nol" is seeded (not free, needs no object), and `angka_tracing_progress` is created.
   - Tracing 10 records 1 and 0, which the child traced; tile 10 shows done when both are.
   - Stroke paths use the Huruf grammar (absolute M, L, Q, C on the 300 grid).

## Open Questions (decided here; the PRD still lists them)
- **Free sample:** the first level of the starting stage only, not of every stage.
- **Tracing free for all ten digits?** No: it follows the number's lock (1–5 free).
- **Stage skip by the child:** no, only the parent changes the stage.
