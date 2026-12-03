## Why
Belajar Angka v1.1 (`update-belajar-angka-v1-1`, built, not yet released or archived) groups the 16 Hitung Benda levels into 4 "Tahap". Parents see two numbering systems ("Tahap 2 · Level 3"), and "Tahap" appears in the header, lock notes, the stage pop-up, Pengaturan Angka and Laporan Angka. It doesn't tell a parent anything an age would.

Levels also differ in four hidden ways (count range, arrangement, answer method, other objects mixed in), but the app shows only the name, so a parent or child can't see what a level adds.

Free access is derived (the first level of the child's starting stage), while the backoffice shows "Gratis" on the first level of every stage. A parent of a child starting at Tahap 3 saw Tahap 1 Level 1 as "Gratis" in the backoffice but paid in the app. The product owner wants to decide per level instead.

## What Changes
- **No more "Tahap".** Levels are one numbered list (Level 1…n). Each level has a recommended age (3, 4, 5 or 6+), and the app and backoffice group levels under "Usia n tahun".
  - **BREAKING (API, unreleased):** level `stage` becomes `age`; the manifest's `stages` becomes `age_groups`; `complete` returns `age_group_completed` instead of `stage_completed`. `GET|PUT /admin/angka/stages` and `angka_stages` are removed.
- **Starting point from age.** The child starts at the first level for their age. Levels for younger ages stay open: "Lebih mudah, boleh dimainkan".
- **Pengaturan Angka is removed for now.** The settings button and screen go, the starting age always comes from the child's age, and Tebalkan shows by each digit's minimum age only.
  - **BREAKING (API, unreleased):** `GET|PUT /children/:id/angka/settings` are removed. `angka_child_settings` is kept but no longer read, so the screen can come back later.
- **What each level practises.** The manifest and the admin level list return, per level, what changed from the previous level (`changes`: range, layout, answer mode, distractors). The app shows chips (count range, arrangement, answer method) and a "Baru: …" line. The backoffice shows a "Beda dari level sebelumnya" column and warns when a level changes more than one thing, its range goes backwards, or it's identical to the previous level.
- **Per-level free toggle.** A publisher marks each level Gratis or Berbayar in the backoffice. Any number of levels can be free.
  - **BREAKING:** the derived rule (first level of the starting stage) is removed; `free` is `is_free`.
  - A non-subscriber's unlock chain skips paid levels, so a free level after a paid one is reachable.
- **Milestone pop-up:** "Tahap n selesai!" becomes "{child} sudah bisa menghitung sampai {max}! Level untuk usia {next} sekarang terbuka."

## Impact
- Builds on `update-belajar-angka-v1-1`; archive that change first. Its requirements on stages are replaced here.
- Affected specs: `angka-sessions`, `angka-content-api`, `angka-content-admin`, `angka-backoffice`, `belajar-angka-screen`.
- Affected code:
  - backend: `db/migrations/V73__angka_levels_by_age.sql`, `models/angka.go`, `services/angka_service.go`, `services/angka_session_service.go`, `services/angka_admin_service.go`, `handlers/*angka*`, `routes/router.go`, `openapi.yaml`, `tests/api/angka_test.go`;
  - app: `lib/data/**/angka*`, `lib/presentation/screens/angka/*`, `lib/constants/app_strings.dart`, `test/contract/openapi.yaml`, Angka tests;
  - backoffice: `src/api/angka.ts`, `src/pages/angka/LevelsTab.tsx`, `AngkaLevelEditorPage.tsx`, the stage modal (removed), tests.
- **Content work after deploy:** review the free toggles, then the level fixes listed in design D7.
