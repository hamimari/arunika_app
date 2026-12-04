## Context
The RFC builds on the Keluarga RFC (families, roles, devices, `play_events`, `learning_daily`, `family_entitlements`, `report_v1` after `family_v1`/`mode_anak`) and on Tanya Alam and Peta Petualangan. None of that exists yet. What exists (checked in code on `feat/laporan-orang-tua`, based on `feat/berburu-huruf`):

- **Accounts:** one parent account (`parents`) owns `children(parent_id)`. Child routes are `/children/:childId/...` with an ownership check that answers 404 `CHILD_NOT_FOUND`. There is no `/v1` prefix, no family, no roles, no device registry, no timezone column.
- **App child selection:** every feature uses the account's first child (`GrowthCubit.firstChildId`); there is no child switcher anywhere.
- **Berburu Huruf:** `bh_checks` (per check, `outcome`, `built`, `reported`, `created_at`), `bh_letter_stats` (current mastery, nightly job), `BhService.Report` (`GET /children/:childId/bh/report?week=YYYY-Www`, already cut for free users), app `LaporanScreen` behind `ParentalGateGuard` in the Huruf hub.
- **Belajar Huruf:** `letter_progress(child_id, letter_id, kenali/dengar/tebalkan_done, updated_at)` — letter tracing is already sent to the server.
- **Belajar Angka:** `angka_question_results` (one row per question, `first_correct`, `answer_mode`, `count`, `answered_at`), `angka_level_progress`, `angka_tracing_progress(child_id, digit, completed_at)`, `AngkaService.Report` (`GET /children/:childId/angka/report`) with **no** Premium cut; app `AngkaReportScreen` exists but no route opens it (`BelajarReportCard` is unused).
- **"Stages" in Angka are age groups 3–6** (V73), not "Tahap 1–n".
- **Akses Premium** is `EntitlementService.HasActiveSubscription(userID)`.
- **Push:** `NotificationService.SendToUser(userID, type, PushMessage{Title, Body, Data})` stores a `notifications` row and sends FCM to every token of the user. App `PushLink` parses `link_type`/`link_id`.
- **Jobs:** goroutines in `main.go` (tickers, "sleep until 01:00 WIB" loop). Logs are `slog`; no Prometheus.
- **App persistence:** `shared_preferences`, files, secure storage; no Drift.
- **Tumbuh tab** = `GrowthScreen` only, visible when `growth_tracking` is on.
- **Migrations:** highest is `V76__create_berburu_huruf.sql`; no branch has a V77. Next free: **V77**.

## Goals / Non-Goals
- Goals: Tumbuh › Belajar shell (weekly card, Huruf and Angka feature cards, week stepping, offline cache), Huruf and Angka detail pages, Beranda "Minggu ini" card, Sunday 19.00 summary push with opt-out, play-time tracking, server-side Premium cut, PAUD-reviewed tips with a backoffice editor, report health and support view, account deletion of the new data, `report_v1` flag.
- Non-Goals (feature does not exist yet; each is a later change once its feature ships): Tanya Alam journal/cards/danger push (LP20–LP25), Peta Petualangan card (LP26), Mode Anak time-up line and exit recap (LP30–LP31, `/recap`), Pengasuh/Orang tua roles and "who else reads" (LP6 second half, LP38–LP39 role checks, LP44), child switcher (LP1), Momen tab, Kartu Koleksi/Dongeng cards, Stimulasi for babies, month trends, per-family timezone, `learning_daily`/`report_skill_daily` aggregates.

## RFC/PRD vs code: mismatches and resolutions
| # | RFC / PRD says | Code reality | Resolution |
|---|---|---|---|
| M1 | Endpoints under `/v1`, family middleware, roles Pemilik/Orang tua/Pengasuh | No `/v1`, no families or roles; parent owns children | Paths `/children/:childId/report…` with the existing ownership check (404). Role rules collapse to "the account holder"; LP38 is met by the ownership check on every call. |
| M2 | `play_events` + `learning_daily` from the Keluarga RFC; outbox writes from feature packages; 30 s aggregation worker; `report_skill_daily`; nightly recompute | None exist. Feature tables already hold one row per server-checked event | D2: server-checked numbers are read straight from the feature tables; only app-only play sessions go to a new, smaller `play_events`. Everything is computed on read; no aggregate tables, no worker. Late events, "bukan itu" flips and deletions are reflected immediately. |
| M3 | `trace_letter` / `trace_digit` are app-only events because "tracing is never sent to the server today" | Both are on the server (`letter_progress`, `angka_tracing_progress`) | No trace events; read the existing tables. |
| M4 | Go `report` package | Flat `services` package | Files `services/report_*.go` in package `services`; "one place computes the numbers" is kept. |
| M5 | `GET /children/{id}/glance` for Beranda; `/recap` | No Pengasuh, no Mode Anak | No `/glance`: Beranda reads the same `GET /children/:childId/report` (parity for free). `/recap` deferred. |
| M6 | `PATCH /me/notifications` | Notification routes are under `/notifications` | `GET` and `PATCH /notifications/preferences`. |
| M7 | Summary per family timezone (WIB/WITA/WIT) | No timezone stored; BH and Angka use fixed WIB days | D4: weeks and the 19.00 send are Asia/Jakarta for everyone. WITA/WIT parents get it at 20.00/21.00 local. Recorded for the Keluarga change. |
| M8 | `report_summary_log(family_id, week_start, user_id)` | No families | Key `(user_id, week_start)`. |
| M9 | `report_tips` with JSONB `rule`, `reviewed_by BIGINT` | Admin ids are UUID; typed columns are easier to validate and edit | Typed columns `feature`, `trigger`, `letters`, `age`; `reviewed_by UUID REFERENCES admin_users`. |
| M10 | Angka "Tahap 2 · Menghitung sampai 5"; tips per stage edited in "Angka › Tahap" (BO-6) | Stages are age groups; no stage settings screen; app hardcodes the tip | Keep the existing app copy "Sekarang di Level {n} (untuk usia {a})"; tips keyed by age group; all tips edited in "Saran mingguan". |
| M11 | Huruf tip "Misi minggu depan memasangkan huruf D … dengan B" | BH mission letter rotates by day; it never pairs letters | Copy changed so it promises nothing the app does not do (seed tips in tasks 1.1). |
| M12 | Huruf settings "Level: Otomatis (sekarang 2)", "Ejaan" | BH has "Level awal" 1–3 and no spelling setting | Keep the existing BH settings widgets. |
| M13 | Tumbuh tabs Pertumbuhan · Momen · Belajar (LP1) | Tumbuh is the growth screen; Momen is not designed | Two segments now; Momen added when designed. |
| M14 | GoRouter routes `/tumbuh?tab=belajar`, `/tumbuh/belajar/huruf` | Tumbuh is a shell tab in an `IndexedStack`; detail pages are pushed `MaterialPageRoute`s | `MainShellState.openTumbuh(segment, week)`; detail pages pushed with `Navigator.push`. |
| M15 | Offline cache in Drift | No Drift | `shared_preferences` JSON per child and week. |
| M16 | Tanya Alam Sunday 16.00 job to remove | Does not exist | Nothing to remove. |
| M17 | Weekly card "HP Bunda", "Tablet hamiz" device names | No device names | D6: device kind (`phone`/`tablet`) per install; app shows "HP ini", "HP", "Tablet", numbered when repeated. |
| M18 | Angka report "days played this week" | Existing code counts the last 7 rolling days | New endpoint counts the calendar week; old endpoint unchanged. |
| M19 | Old report routes 410 after one release | Old app 3.1 reads them | Keep both old endpoints working this change (shared helpers; Angka gets the Premium cut); 410 in a later change. |
| M20 | Backfill 28 days of events | Nothing to backfill: server-checked numbers come from the source tables; minutes never existed | No backfill; the card says when minute counting started. |
| M21 | `report_v1` after `family_v1` and `mode_anak`; rollout off → staff → 10% → all | Neither flag exists; flags are global booleans | `report_v1` stands alone; staging first, then on for everyone. |
| M22 | `report_tips` column `rule` JSONB | `rule`/`trigger` are SQL keywords, and typed columns validate better | Column `rule_kind` (JSON field `rule`). |

## Decisions

### D1. One module owns every number
`ReportService` (services/report_service.go) builds the weekly card, the feature cards, both detail pages, the Beranda numbers and the summary text from the same helper functions. `BhService.Report` and `AngkaService.Report` keep their response shapes for old apps but call the same helpers, so the old screens, the new screens and the push cannot disagree (LP32).

### D2. Sources and compute-on-read
| Number | Source |
|---|---|
| Minutes, devices, favourite feature | `play_events` (kind `session`) |
| Objects found, letters recognised, words built, Huruf mastery, PAUD goals, Huruf tip | `bh_checks` (+ `bh_words` for words and examples) |
| Angka header | `angka_level_progress` + published level ladder (existing `loadLadder`) |
| Angka accuracy per count/method, weak counts | `angka_question_results` |
| Tebalkan digits | `angka_tracing_progress` |
| Active days | union of local days from `play_events`, `bh_checks`, `angka_question_results`, `angka_tracing_progress`, `letter_progress.updated_at` |

A weekly report is about 10 indexed queries on one child's rows; no cache. Add `learning_daily`-style aggregates only if p95 of `GET /report` exceeds 300 ms in production (logged per request with `slog`, `report_ms`).

### D3. Windows and vocabulary
- Week = Monday 00.00 to next Monday 00.00, Asia/Jakarta (fixed UTC+7). Query param `week=YYYY-Www` (ISO week, as BH already uses); empty = current week. Allowed: current week and the 11 before it; anything else → 400 `INVALID_WEEK`.
- 14-day window for mastery and accuracy ends at `until = min(now, week end)`: `[until − 14 days, until)`. Feature "used" window: `[week end − 28 days, week end)`.
- Shared state vocabulary in the API: `strong | nearly | practice`. Huruf labels Lancar / Sedang belajar / Belum; Angka labels Lancar (≥ 85%) / Hampir (60–84%) / Perlu latihan (< 60%), and "Belum dicoba" with no answers. Huruf `strong` = BH rule (≥ 3 right checks, ≥ 1 built, no confusion), `nearly` = ≥ 1 right check.
- Angka header (level, stars, levels done) is current state; it has no history, so a past week shows today's values (labelled by the week but noted in tasks).

### D4. Weekly summary
Every 15 minutes a ticker calls `ReportSummaryJob.RunOnce(now)`. It acts only when `report_v1` is on and the WIB time is Sunday 19:00–23:59. Candidates are parents (not deleted) with at least one child that had activity in the week. Per parent: insert `report_summary_log(user_id, week_start, 'pending')` `ON CONFLICT DO NOTHING`; continue only if the row was inserted (a crash or a second instance never sends twice). Opted out → `skipped_off`; no active child → `skipped_empty`; else `SendToUser(type "weekly_summary")` → `sent` (or `failed` when the notification row could not be stored). The text uses the same `weeklyNumbers` helper as `GET /report`.

### D5. Premium cut
Builders per page: `buildWeekly` (always full), `buildHurufFree/Premium`, `buildAngkaFree/Premium`, plus `tip`/`tip_locked` on cards. Free responses **omit** the Premium keys (Go structs with pointer/`omitempty` fields left nil). A table test asserts every Premium key is absent from free JSON. Lapsed subscription = free view; nothing is deleted (LP36). Upgrade prompts in the report go to `/premium`, which is already behind `ParentalGateGuard` (LP37).

### D6. Play-time tracking
The app records foreground time per feature (`huruf`, `berburu_huruf`, `angka`, `dongeng`, `kartu_ar`) through a `PlayTimeScope` widget around each feature screen. Events carry only ids, feature, start, seconds and device kind; no content, names or places (LP40). Each install has a random `device_id` (UUID v4 in `shared_preferences`); the server returns device ids with minutes so the app can label its own device "HP ini". Event ids are minted on device; the server upserts on id (`ON CONFLICT DO NOTHING`), so retries never double count. Tracking and upload run only while `report_v1` is on.

### D7. Tips
`report_tips` rows are chosen by rule on the server, never generated. Triggers: `huruf_confusion` (optional exact letter pair), `huruf_next_letter` (optional letter), `angka_age` (optional age group 3–6), `umum` (fallback). Most specific match wins; ties rotate by ISO week number; then `umum`; then a built-in default (same text as the seed). Only `live` tips are used; going live needs the publisher role and records `reviewed_by`/`reviewed_at` (LP-BO1). Placeholders are whitelisted per feature and validated on save.

### D8. Detail pages and entry points
- Huruf: one `HurufReportScreen` (design BhLaporan) behind `ParentalGateGuard` (LP14), opened from the Tumbuh Huruf card and from the Huruf hub's "Laporan untuk orang tua" (LP3). BH `LaporanScreen` is deleted; its settings move into a reusable `HurufSettingsSection`.
- Angka: existing `AngkaReportScreen` (design AlLapor), now fed by `GET /report/angka`, opened from the Tumbuh Angka card (PRD: "Angka card link → AlLapor").
- Tumbuh opens on the Belajar segment when `report_v1` is on (the design's default state); the segment choice is kept while the app runs.

### D9. Privacy
No photos, words heard, place labels or names are stored in `play_events`. Push text is built from a whitelist of templates with the child's name and at most two numbers; a test renders every template and fails on growth, photo or danger words (LP28, LP40). Backoffice shows counts only; the support view numbers children ("Anak 1") instead of naming them (LP-BO3). Account deletion removes every new row (UU PDP). `play_events` older than 120 days are purged daily (enough for the 12 weeks a parent can step back).

### D10. Relation to unarchived changes
`add-berburu-huruf` (requirement "Parent Report") and `update-belajar-angka-v1-1` ("Angka parent report") are not archived, so their specs cannot be MODIFIED here. Their endpoints stay as specified, with two behaviour changes recorded in `parent-report-api`: the Angka report is now cut for free users, and BH totals exclude checks reported "bukan itu".

## Open questions → decisions (defaults chosen)
| Question (source) | Default |
|---|---|
| Is the full Tanya Alam journal Premium? (PRD) | N/A until Tanya Alam ships; danger notices stay free (PRD). |
| Does Pengasuh get danger pushes? (PRD) | N/A (no roles, no Tanya Alam). |
| Kartu Koleksi and Dongeng cards at launch? (PRD) | No cards; Dongeng and Kartu AR minutes still count in the weekly card. |
| Baby (Stimulasi) in Tumbuh › Belajar? (PRD) | Same empty state as any child who has not played: "Laporan muncul setelah {nama} bermain Huruf atau Angka." |
| Free Jurnal Alam PDF export? (PRD) | N/A. |
| 30-second aggregation delay acceptable? (RFC) | Moot: computed on read, a finished level shows at once. |
| Is a 5,000-event cap enough offline? (RFC) | Queue cap 2,000 sessions (oldest dropped); a session is one feature visit, so this is months of play. |
| Huruf tips by rule or per letter? (RFC) | By rule, with an optional exact letter pair or single letter for PAUD-written specifics. |
| Peta outbox in phase 1? (RFC) | N/A. |
| Default Tumbuh segment | Belajar when `report_v1` is on, else Pertumbuhan. |
| Child switcher | Not built: the app is single-child everywhere today; the header shows the first child's name and photo placeholder without a dropdown. |
| Summary for several children | One push; names the first two active children, no numbers (see copy in tasks). |
| Summary "opened" metric | `notifications.is_read` of the summary notification; the app marks it read when the push is tapped. |
| Seeded tips not reviewed by a PAUD teacher | Seeds are the copy already shipped in the app; seeded `live` with `reviewed_by NULL`; the content team reviews them in the backoffice before `report_v1` goes to everyone. |
| Golden tests (RFC) | Widget tests with finders instead; the repo has no golden infrastructure. |

## Risks / Trade-offs
- Compute-on-read cost grows with history → bounded by the 14/28-day windows and child-scoped indexes; the p95 log line triggers aggregates if needed.
- Minutes depend on the app being updated → the card says "Waktu main mulai dihitung {tanggal}" until a full week exists.
- WIB-only weeks for WITA/WIT families → documented; fixed when Keluarga adds a family timezone.
- A child holding the phone can open Tumbuh (no Mode Anak yet) → the report has no child-facing scores; the Huruf page (settings) is behind the parental gate; upgrade goes through `/premium`'s gate.
- Free Angka report on old app versions shows empty sections after the cut → accepted; LP35 requires the server cut.

## Migration Plan
1. Deploy backend (V77 seeds `report_v1 = false` and live seed tips). Old endpoints keep working.
2. Content team reviews seed tips in "Saran mingguan".
3. Release the app (tracking and screens hidden while the flag is off).
4. Turn `report_v1` on. Flags are global on/off (`app_feature_flags` has no percentage or audience), so the RFC's "staff, then 10%" stages are replaced by testing on staging with the flag on, then switching it on in production. The summary job starts sending the first Sunday after the flag is on.
Rollback: turn `report_v1` off (screens hide, tracking stops, job stops). Tables are additive.
