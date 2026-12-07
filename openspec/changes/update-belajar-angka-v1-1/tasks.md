> Both passes are done: the ladder (V71) and Tebalkan angka (V72: number 0, tracing progress).

## 1. Backend: data
- [x] 1.1 Write `V71__belajar_angka_v1_1.sql` (design D8):
  - create `angka_stages`, `angka_child_settings`, `angka_question_results` and `angka_tracing_progress`;
  - add `angka_sessions.weak_counts` and `distractor_ids`;
  - change the number check to 0–20 and seed 0;
  - map the existing levels, seed the 13 new drafts, and renumber;
  - abandon in-progress sessions and set start stages;
  - drop `is_free`.
- [x] 1.2 `models/angka.go`: stage, settings, result and tracing models; the new level and number content fields.

## 2. Backend: generator
- [x] 2.1 `angkagen`: the 320 × 240 area, the 7 layouts, distractors, easy-first, review, weak weighting and ten-frame cells (D4).
- [x] 2.2 Regenerate the golden fixture over every layout and option. Property tests: coverage, no repeats, inside the area, no overlap for scatter, and deterministic output.

## 3. Backend: services and API
- [x] 3.1 Level validation and defaults (D3); review range from the stage; legacy layout mapping.
- [x] 3.2 Unlock order, free access and start stage (D1, D2) in the manifest, the level and session start; remove `set-free` and `unset-free`.
- [x] 3.3 Sessions:
  - weak and distractor snapshots;
  - `max_wrong_tries` finishing;
  - `angka_question_results` writes;
  - `stage_completed`;
  - unlocks by order.
- [x] 3.4 Settings and report endpoints (D6).; tracing complete, number `tebalkan` content, and 10 as parts.
- [x] 3.5 Admin:
  - `GET|PUT /admin/angka/stages`;
  - level list with stage, mode, layout, distractors, review and the 14-day accuracy;
  - number 0.
- [x] 3.6 `openapi.yaml`, router, and account deletion covering the new child tables.
- [x] 3.7 Tests: unit, API (`tests/api/angka_test.go`) and database. Run `go build`, `go vet`, `gofmt` and `go test ./...`.

## 4. App
- [x] 4.1 Port the generator to `lib/core/angka/question_generator.dart`; copy the golden fixture; parity and property tests.
- [x] 4.2 Models, API and repository: manifest stages, settings, report and session fields., tracing complete and number tebalkan.
- [x] 4.3 Belajar Angka screen: the stage cards, Kenal Angka 0–10, the settings entry, and the stage-complete pop-up.
- [x] 4.4 Question screen: layouts, distractors, ten-frame cells, Pilih dari 3, and the second-wrong reveal.
- [x] 4.5 Number screen: the numeral with "Dengar bunyi", then Tebalkan only (no Kenali/Dengar tabs, no "rapi" panel; a note when the digit can't be traced); the no-star pop-up. `TracingThresholds.enforceDirection` and `acceptMirror`.
- [x] 4.6 Pengaturan Angka screen behind the parental gate (stage choice and the Tebalkan switch).
- [x] 4.7 Laporan Angka screen and the Tumbuh "Belajar" card.
- [x] 4.8 Widget and unit tests; run `flutter analyze` and `flutter test`.

## 5. Backoffice
- [x] 5.1 `api/angka.ts` types and calls: stages, new level fields, number tebalkan, and the removal of set/unset-free.
- [x] 5.2 LevelsTab: grouped by stage, the new columns, accuracy flags, and the Atur tahap modal.
- [x] 5.3 Level editor:
  - stage, answer method, layout cards with validation messages, distractors, review, and toggles;
  - the auto-free note and read-only "Terbuka setelah";
  - a preview for every layout and pick-3.
- [x] 5.4 NumbersTab and NumberDrawer: 0–20; the Tebalkan section reusing `StrokeEditor` in single-case mode.
- [x] 5.5 Update the vitest tests and the contract file; run `tsc`, `eslint` and `vitest`. Do not run prettier.

## 6. Verify
- [x] 6.1 `openspec validate update-belajar-angka-v1-1 --strict`.
