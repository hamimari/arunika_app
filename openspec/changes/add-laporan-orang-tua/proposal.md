## Why
Parents pay to see their child learn, but each Belajar feature built its own parent view: Berburu Huruf has "Laporan huruf" behind a parental gate in the Huruf hub, Belajar Angka has a "Laporan Angka" screen that no route opens, and nothing tells a parent how long or how often the child played. The PRD "Laporan Orang Tua" gathers every parent-facing learning number into one place, **Tumbuh › Belajar**, with one way of counting so the weekly card, the feature cards, the detail pages, the Beranda card and the Sunday summary push always agree.

Sources: `PRD — Laporan Orang Tua (Tumbuh › Belajar, parent report).md` (LP1–LP44, LP-BO1–BO3), `RFC — Laporan Orang Tua (Tumbuh › Belajar).md` (Dec 4, 2026) and the design canvas `Laporan Orang Tua — semua desain.html` (boards FmBeranda, FmTumbuh, BhLaporan, AlLapor; the other boards are out of scope, see design.md).

The RFC assumes systems that do not exist in the code yet (the Keluarga family/roles/devices module, `play_events`/`learning_daily`, Mode Anak, Tanya Alam, Peta Petualangan, family timezone). This change builds the report on what exists today (one parent account owning `children`, Berburu Huruf, Belajar Huruf, Belajar Angka, Akses Premium via `user_subscriptions`, FCM push) and leaves clean extension points for the rest. Every mismatch and its resolution is listed in design.md.

## What Changes
**Backend (`arunika-backend`)**
- Migration `V77__create_parent_report.sql`: `play_events` (app-reported play sessions only: minutes per feature per device, no content), `report_tips` (PAUD-reviewed "Saran mingguan"), `notification_preferences` (`weekly_summary` on/off), `report_summary_log` (one row per parent per week, written before the push), the `report_v1` flag (off) and seed tips copied from the copy the app ships today.
- New report module (`services/report_*.go`) that owns every parent-facing number, computed on read from the feature tables (`bh_checks`, `angka_question_results`, `angka_level_progress`, `angka_tracing_progress`, `letter_progress`) plus `play_events`; Monday–Sunday Asia/Jakarta weeks; 14-day mastery/accuracy windows; one shared state vocabulary `strong | nearly | practice`.
- App API: `POST /children/:childId/play-events`, `GET /children/:childId/report?week=`, `GET /children/:childId/report/huruf?week=`, `GET /children/:childId/report/angka?week=`, `GET|PATCH /notifications/preferences`.
- Premium cut on the server: free families get the weekly card, card headlines and totals; mastery grid, PAUD goals, per-count/per-method accuracy, tracing line and every tip are omitted from the JSON. The existing `GET /children/:childId/angka/report` gets the same cut; `GET /children/:childId/bh/report` keeps its cut and now uses the shared counting helpers.
- Sunday 19.00 WIB weekly summary job (one push per parent covering all active children, at most two numbers, never growth, photos or danger detail), idempotent through `report_summary_log`; daily purge of `play_events` older than 120 days.
- Admin API: `/admin/report/tips` (list, create, update; going live needs the publisher role), `/admin/report/health`, `/admin/users/:id/report-state` (numbers only, no names or content).
- Account deletion removes `play_events`, `notification_preferences` and `report_summary_log` rows.

**Backoffice (`arunika-backoffice`)**
- New menu group "Laporan Orang Tua" with **Saran mingguan** (tips table, editor with placeholder preview, review/publish) and **Kesehatan laporan** (events received/late/rejected per day, Sunday summaries sent/opened/failed, opt-outs).
- User detail gets a "Laporan anak" section (per child: last activity and this week's numbers; no names, photos or words).

**App (`arunika_app`, worktree `arunika_app_bh`)**
- Tumbuh tab becomes two segments, **Pertumbuhan · Belajar** (Momen is not designed yet). Belajar shows the weekly card ("Minggu ini · 11–17 Nov": minutes with change, active days, devices, favourite feature, minutes per device), the Huruf and Angka feature cards with headline, progress and one tip (free: "Saran tersedia di Akses Premium"), week stepping (12 weeks), the Sunday-summary switch, "Diperbarui …" stamp and an offline cache.
- One Huruf detail page (`HurufReportScreen`, design BhLaporan) replaces Berburu Huruf's `LaporanScreen` and is opened from both the Tumbuh card and the Huruf hub; the Angka detail (`AngkaReportScreen`, design AlLapor) reads the new endpoint and gets the free-tier cut.
- Beranda "Minggu ini" card (design FmBeranda) with three numbers and "Lihat perkembangan".
- `PlayTimeTracker` records foreground time per Belajar feature and uploads `play_events` in batches (offline queue).
- Push link type `report` opens Tumbuh › Belajar for the child and week of the Sunday summary.
- New fail-closed feature flag `report_v1`.

## Impact
- Affected specs (all ADDED): `parent-report-api`, `parent-report-admin`, `weekly-summary`, `parent-report-app`, `parent-report-backoffice`, `account-deletion` (report data), `app-feature-flags` (`report_v1`).
- Depends on `add-berburu-huruf` and `update-belajar-angka-v1-1` (not yet archived); the requirements here supersede their parent-report requirements where they differ (design.md D10).
- Affected code:
  - `arunika-backend`: new `db/migrations/V77__create_parent_report.sql`, `models/report.go`, `services/report_week.go`, `services/report_events.go`, `services/report_service.go`, `services/report_huruf.go`, `services/report_angka.go`, `services/report_tips.go`, `services/report_summary.go`, `services/report_admin_service.go`, `handlers/report_handler.go`, `handlers/admin_report_handler.go`; changed `services/bh_service.go`, `services/angka_service.go`, `services/notification_service.go`, `handlers/notification_handler.go`, `services/account_deletion_service.go`, `routes/router.go`, `registry/registry.go`, `main.go`, `openapi.yaml`, tests.
  - `arunika-backoffice`: new `src/api/report.ts`, `src/pages/report/`, `src/pages/users/ChildReportState.tsx`; changed `App.tsx`, `AppLayout.tsx`, `UserDetailPage.tsx`, `src/test/contract/openapi.yaml`, tests.
  - `arunika_app`: new `lib/features/report/`; changed `main_shell.dart`, `app_router.dart`, `growth_screen.dart`, `new_home_screen.dart`, `angka_report_screen.dart`, `hub_section.dart`, `push_link.dart`, `push_notification_service.dart`, `notification_api.dart`, `feature_flags_notifier.dart`, `api_paths.dart`, `app_strings.dart`, `locator.dart`, `belajar_tab.dart`, `test/contract/openapi.yaml`; removed `lib/features/berburu_huruf/ui/laporan_screen.dart`.
