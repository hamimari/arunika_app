Implement in this order. Read `design.md` first (mismatch table M1–M22 and decisions D1–D10). Repos: `../arunika-backend`, `../arunika-backoffice`, and this worktree (`arunika_app_bh`, the `arunika_app` package). Every repo is already on branch `feat/laporan-orang-tua`. Do not edit any applied migration. Time zone everywhere = Asia/Jakarta fixed UTC+7 (reuse `bhJakarta` in Go). All JSON responses use the existing envelope `{"data": …}`; errors use `{"error": "<message>", "code": "<CODE>"}`.

## 1. Backend (`arunika-backend`)

- [x] 1.1 Migration `db/migrations/V77__create_parent_report.sql` (exactly this content; `IF NOT EXISTS` like the others):
  ```sql
  -- V77: Laporan Orang Tua (Tumbuh › Belajar) — app play sessions, PAUD-reviewed
  -- weekly tips, the weekly summary opt-out and send log, and the report_v1 flag.
  -- No photos, words, places or names are stored here.

  CREATE TABLE IF NOT EXISTS play_events (
      id          UUID PRIMARY KEY,
      child_id    UUID        NOT NULL REFERENCES children(id) ON DELETE CASCADE,
      device_id   UUID        NOT NULL,
      device_kind TEXT        NOT NULL CHECK (device_kind IN ('phone', 'tablet')),
      feature     TEXT        NOT NULL CHECK (feature IN ('huruf', 'berburu_huruf', 'angka', 'dongeng', 'kartu_ar')),
      kind        TEXT        NOT NULL DEFAULT 'session' CHECK (kind IN ('session')),
      started_at  TIMESTAMPTZ NOT NULL,
      duration_s  INTEGER     NOT NULL CHECK (duration_s BETWEEN 1 AND 3600),
      local_day   DATE        NOT NULL,
      received_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
  );
  CREATE INDEX IF NOT EXISTS play_events_child_day_idx ON play_events (child_id, local_day);
  CREATE INDEX IF NOT EXISTS play_events_received_idx ON play_events (received_at);

  CREATE TABLE IF NOT EXISTS report_tips (
      id          BIGSERIAL   PRIMARY KEY,
      feature     TEXT        NOT NULL CHECK (feature IN ('huruf', 'angka', 'umum')),
      rule_kind   TEXT        NOT NULL CHECK (rule_kind IN ('huruf_confusion', 'huruf_next_letter', 'angka_age', 'umum')),
      letters     TEXT[]      NOT NULL DEFAULT '{}',
      age         SMALLINT    CHECK (age BETWEEN 3 AND 6),
      text        TEXT        NOT NULL CHECK (char_length(text) BETWEEN 10 AND 280),
      min_age     SMALLINT    CHECK (min_age BETWEEN 2 AND 8),
      max_age     SMALLINT    CHECK (max_age BETWEEN 2 AND 8),
      status      TEXT        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'review', 'live')),
      reviewed_by UUID        REFERENCES admin_users(id),
      reviewed_at TIMESTAMPTZ,
      updated_by  UUID        REFERENCES admin_users(id),
      created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      CHECK (min_age IS NULL OR max_age IS NULL OR min_age <= max_age)
  );
  CREATE INDEX IF NOT EXISTS report_tips_live_idx ON report_tips (feature, rule_kind) WHERE status = 'live';

  CREATE TABLE IF NOT EXISTS notification_preferences (
      user_id                   UUID        PRIMARY KEY REFERENCES parents(id) ON DELETE CASCADE,
      weekly_summary            BOOLEAN     NOT NULL DEFAULT TRUE,
      weekly_summary_changed_at TIMESTAMPTZ,
      updated_at                TIMESTAMPTZ NOT NULL DEFAULT NOW()
  );

  CREATE TABLE IF NOT EXISTS report_summary_log (
      user_id         UUID        NOT NULL REFERENCES parents(id) ON DELETE CASCADE,
      week_start      DATE        NOT NULL,
      status          TEXT        NOT NULL CHECK (status IN ('pending', 'sent', 'skipped_off', 'skipped_empty', 'failed')),
      children_count  SMALLINT    NOT NULL DEFAULT 0,
      notification_id UUID,
      delivered       SMALLINT    NOT NULL DEFAULT 0,
      failed          SMALLINT    NOT NULL DEFAULT 0,
      created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      sent_at         TIMESTAMPTZ,
      PRIMARY KEY (user_id, week_start)
  );
  CREATE INDEX IF NOT EXISTS report_summary_log_week_idx ON report_summary_log (week_start, status);

  INSERT INTO app_feature_flags (key, name, description, is_enabled) VALUES
      ('report_v1', 'Laporan Orang Tua', 'Tumbuh › Belajar, Beranda "Minggu ini", play-time tracking and the Sunday summary.', FALSE)
  ON CONFLICT (key) DO NOTHING;

  -- Seed tips: the copy the app ships today, so the report is never empty.
  INSERT INTO report_tips (feature, rule_kind, text, status) VALUES
      ('huruf', 'huruf_confusion', '{nama} sering tertukar {huruf_kecil} dan {tertukar_kecil}. Minggu depan, ajak ia berburu benda berawalan {tertukar} ({contoh}) lalu benda berawalan {huruf}.', 'live'),
      ('huruf', 'huruf_next_letter', 'Minggu depan, ajak {nama} berburu benda berawalan {huruf}, misalnya {contoh}.', 'live'),
      ('angka', 'angka_age', 'Saat makan, ajak {nama} menghitung {jumlah} sendok sambil menyentuhnya satu per satu.', 'live'),
      ('umum', 'umum', 'Ajak {nama} bercerita tentang permainan favoritnya minggu ini.', 'live');
  ```
  The seed `INSERT` has no natural key; guard it with `WHERE NOT EXISTS (SELECT 1 FROM report_tips)` (rewrite as `INSERT … SELECT … WHERE NOT EXISTS`) so a re-run inserts nothing.

- [x] 1.2 Models `models/report.go`: `PlayEvent` (table `play_events`, fields as columns; `LocalDay time.Time gorm:"type:date"`), `ReportTip` (table `report_tips`; `Letters TextArray gorm:"type:text[]"`, `RuleKind string gorm:"column:rule_kind" json:"rule"`), `NotificationPreference` (table `notification_preferences`), `ReportSummaryLog` (table `report_summary_log`). Constants: `PlayFeatureHuruf="huruf"`, `PlayFeatureBerburuHuruf="berburu_huruf"`, `PlayFeatureAngka="angka"`, `PlayFeatureDongeng="dongeng"`, `PlayFeatureKartuAr="kartu_ar"`; `ReportStateStrong="strong"`, `ReportStateNearly="nearly"`, `ReportStatePractice="practice"`; summary statuses; tip rule kinds.

- [x] 1.3 Week helper `services/report_week.go`:
  - `type ReportWeek struct { ISO string; From, To time.Time /* Monday 00:00 WIB, next Monday 00:00 WIB */ }` with `FromDate()`/`ToDate()` (`To − 1 day`, "2006-01-02").
  - `func ParseReportWeek(week string, now time.Time) (ReportWeek, error)`: empty → current ISO week in WIB; parse `%d-W%d` (week 1–53, and the week must exist in that year: Dec 28 is always in the last ISO week); Monday from Jan 4 as `parseISOWeek` in `bh_service.go` does. Error `ErrInvalidWeek` (new, → 400 `INVALID_WEEK`) when malformed, after the current week, or more than 11 weeks before the current week.
  - `func (w ReportWeek) Prev() *string` (nil when Prev would be out of range) and `Next() *string` (nil for the current week).
  - `var reportZone = bhJakarta`; `func reportLocalDay(t time.Time) time.Time` = `bhDay(t)`.

- [x] 1.4 Play events `services/report_events.go` + handler:
  - Request `POST /children/:childId/play-events` (JWT, `RateLimitMiddleware(rdb, "play-events", 60, time.Minute)`), body:
    ```json
    {"events":[{"id":"<uuid v4>","device_id":"<uuid>","device_kind":"phone","feature":"angka","kind":"session","started_at":"2026-11-18T09:12:00+07:00","duration_s":420}]}
    ```
  - 400 `INVALID_REQUEST` when the body is not JSON, `events` is missing/empty or has more than 200 items. 404 `CHILD_NOT_FOUND` when the child is not the caller's (same check as `BhService.ownedChild`).
  - Per event validation (rejected events never fail the request): `invalid_id` (not a UUID), `invalid_device` (device_id not a UUID or device_kind not `phone|tablet`), `invalid_feature`, `invalid_kind` (≠ `session`), `invalid_duration` (not 1–3600), `invalid_time` (`started_at` > now + 5 min, or < now − 30 days).
  - Valid events: `INSERT … ON CONFLICT (id) DO NOTHING` in one transaction, `local_day = reportLocalDay(started_at)`, `child_id` from the path (an existing id that belongs to another child is a duplicate, never moved).
  - Response 200 `{"data":{"accepted":3,"duplicates":1,"rejected":[{"id":"…","reason":"invalid_duration"}]}}`.
  - Rejected count per WIB day in Redis: `INCRBY report:rejected:<YYYY-MM-DD> n`, `EXPIRE` 40 days (ignore Redis errors, log `slog.Warn`).
  - Never log event contents beyond counts.

- [x] 1.5 Shared Berburu Huruf helpers (refactor in `services/bh_service.go`, behaviour of existing endpoints otherwise unchanged):
  - `bhWeekTotals(tx, childID, from, to) (found, lettersRecognised, built int, err)`: over `bh_checks` with `created_at >= from AND created_at < to AND NOT reported`: `found = COUNT(DISTINCT word_id) FILTER (WHERE outcome IN ('right','other_letter'))`, `letters_recognised = COUNT(DISTINCT letter) FILTER (WHERE outcome='right')`, `built = COUNT(*) FILTER (WHERE outcome='right' AND built)`. `BhService.Report` uses it (so it now excludes reported checks — D10).
  - `bhLetterWindow(tx, childID, since, until) (map[letter]bhLetterAgg, err)` with `found`, `built`, `attempts` (all checks), `words` (distinct right words, sorted), `confusions` (same SQL as `RecomputeLetter`, bounded by `until`). `RecomputeLetter` uses it with `until = now`, so mastery is computed one way (`bhMastery`).
  - `bhGoals(tx, childID) []BhReportGoal` (move the existing goal code out of `Report`; all-time, unchanged formula: done when right/total ≥ 80%, progress = right×100/total, else not_started).
  - `bhFocus(letters map) *BhSuggestion` (move the existing "largest confusion" pick; tie → alphabetically smaller `confused_with`).

- [x] 1.6 Shared Angka helper and Premium cut (`services/angka_service.go`):
  - Extract the body of `Report` into `angkaReportCore(tx, child, now, until time.Time, weekFrom, weekTo *time.Time) (*AngkaReport, error)`; accuracy windows use `answered_at >= until−14d AND answered_at < until`; `countAccuracy` and `weakCounts` get an `until` argument. When `weekFrom/weekTo` are set, `DaysPlayedWeek` = distinct WIB dates of `angka_question_results` in `[weekFrom, weekTo)`; when nil, keep today's rolling 7 days (old endpoint unchanged).
  - Add `Full bool json:"full"` to `AngkaReport`. `AngkaService.Report` (old `GET /children/:childId/angka/report`): if `!HasActiveSubscription(userID)` set `PerCount=[]`, `PerMode=[]`, `TracingDone=[]`, `Full=false`; else `Full=true`.

- [x] 1.7 `services/report_service.go`: `type ReportService struct { db *gorm.DB; rdb *redis.Client; entitlement *EntitlementService; bh *BhService; angka *AngkaService; flags *FeatureFlagService; now func() time.Time }`, constructor `NewReportService(...)`. Child lookup = `children WHERE id=? AND parent_id=? AND is_deleted=false` else `ErrChildNotFound`. Child name for copy: trimmed `Name`, or `Si kecil` when empty.
  - `weeklyNumbers(childID, week) (WeeklyNumbers, error)` — the only place these numbers are computed (used by `/report`, Beranda via `/report`, the summary job and admin report-state):
    - Per device: `seconds = SUM(duration_s)` over `play_events` where `child_id=?`, `kind='session'`, `local_day BETWEEN week.From and week.To−1d`; `minutes = (seconds + 30) / 60`. `minutes` (total) = **sum of the per-device minutes** (so "16 + 26 = 42" always holds). `devices` sorted by minutes desc then id; devices with 0 minutes dropped.
    - `minutes_prev`: same total for the previous week, or `null` when the child has no session event with `local_day < week.From`.
    - `minutes_since`: `MIN(local_day)` of the child's session events (YYYY-MM-DD) or `null`.
    - `active_days`: count of distinct WIB dates in the week from the union of `play_events.local_day`, `bh_checks.created_at`, `angka_question_results.answered_at`, `angka_tracing_progress.completed_at`, `letter_progress.updated_at` (all `timestamptz`; convert with `(ts AT TIME ZONE 'Asia/Jakarta')::date`).
    - `found` = `bhWeekTotals(...).found` (same number as the Huruf detail).
    - `favourite`: the feature with the most session seconds in the week; tie → order `berburu_huruf, huruf, angka, dongeng, kartu_ar`; `null` with no sessions.
    - `has_activity = active_days > 0`.
  - `GET /children/:childId/report?week=` → 200:
    ```json
    {"data":{
      "child":{"id":"<uuid>","name":"hamiz"},
      "week":"2026-W47","from":"2026-11-16","to":"2026-11-22","is_current":true,
      "prev_week":"2026-W46","next_week":null,
      "generated_at":"2026-11-20T05:00:00Z","premium":false,
      "weekly":{"minutes":42,"minutes_prev":34,"minutes_since":"2026-11-03","active_days":5,"found":9,
                "devices":[{"id":"<uuid>","kind":"tablet","minutes":26},{"id":"<uuid>","kind":"phone","minutes":16}],
                "favourite":"berburu_huruf","has_activity":true},
      "features":[
        {"feature":"huruf","played_this_week":true,"strong_letters":7,"total_letters":26,"tip":null,"tip_locked":true},
        {"feature":"angka","played_this_week":false,"range":{"min":1,"max":10},"levels_done":2,"levels_total":4,"tip":null,"tip_locked":true}
      ]}}
    ```
    - `features` order Huruf, Angka. A feature appears only if used in `[week.To − 28 days, week.To)`: Huruf = any `bh_checks`, `letter_progress.updated_at`, or `play_events.feature IN ('huruf','berburu_huruf')` in that window; Angka = any `angka_question_results`, `angka_tracing_progress`, or `play_events.feature='angka'`. `played_this_week` = same sources inside the week.
    - Huruf card: `strong_letters` = number of letters whose state is `strong` in the Huruf 14-day window (exactly the detail page's `mastery` computation, 1.8), `total_letters = 26`.
    - Angka card: `range`, `levels_done`, `levels_total` from `angkaReportCore` header (current state).
    - Tips: premium → `tip` = the same text as that feature's detail page tip (1.10; may be `null`), `tip_locked=false`; free → `tip=null`, `tip_locked=true`.
    - Errors: 400 `INVALID_WEEK`, 404 `CHILD_NOT_FOUND`, 401.
    - Log one line per request: `slog.Info("report", "kind", "weekly", "report_ms", ms)` (no child data).

- [x] 1.8 `services/report_huruf.go` — `GET /children/:childId/report/huruf?week=`:
  - `until = min(now, week.To)`, `since = until − 14 days`; `window = {"from": since date, "to": (until − 1ns) date}`.
  - Free:
    ```json
    {"data":{"week":"2026-W47","from":"2026-11-16","to":"2026-11-22","generated_at":"…","premium":false,
             "totals":{"found":9,"letters_recognised":7,"built":5},"tip_locked":true}}
    ```
    (keys `window`, `mastery`, `goals`, `tip` absent.)
  - Premium adds `"window":{…}`, `"mastery":[26 entries A–Z]`, `"goals":[4]`, `"tip":"…"|null`, `"tip_locked":false`. Mastery entry: `{"letter":"B","state":"strong","found":3,"built":2,"attempts":4,"words":["bantal","bola","buku"],"confusions":{"D":1}}`; `state` = `bhMastery(found, built, confusions)` mapped `lancar→strong`, `belajar→nearly`, `belum→practice`; letters with no checks → `practice` with zeros, `words: []`, `confusions: {}`.
  - Goals: `[{"key":"bentuk_nama_huruf","status":"done","progress":100,"level":null},{"key":"bunyi_awal",…,"level":1},{"key":"suku_kata",…,"level":2},{"key":"susun_huruf",…,"level":3}]` from `bhGoals`.
  - Builders `buildHurufFree(data)` / `buildHurufPremium(data)` over the same loaded data.

- [x] 1.9 `services/report_angka.go` — `GET /children/:childId/report/angka?week=`:
  - `angkaReportCore(child, now, until=min(now, week.To), &week.From, &week.To)`.
  - Free: `{"data":{"week","from","to","generated_at","premium":false,"header":{"age":4,"level":3,"range":{"min":1,"max":5},"levels_done":2,"levels_total":4,"stars":5,"stars_max":12,"days_played_week":4},"tip_locked":true}}`.
  - Premium adds `"per_count":[{"count":1,"attempts":5,"first_correct_pct":100,"state":"strong"}]` (`state` null when pct null; strong ≥ 85, nearly 60–84, practice < 60), `"weak_counts":[4,5]` (`weakCounts`: ≥ 2 answers and < 85%, weakest first, max 3), `"per_method":[{"mode":"pick3","attempts":20,"pct":88,"levels":[3,4]}]` (modes `models.AngkaAnswerPick3`, `models.AngkaAnswerPad`; omit a mode with 0 attempts), `"digits":[{"digit":0,"done":false} … {"digit":9,…}]` (exactly 10 entries 0–9 from `angka_tracing_progress`; 10 adds nothing), `"tip":"…"|null`, `"tip_locked":false`.

- [x] 1.10 Tips `services/report_tips.go`:
  - `selectTip(feature, ctx TipContext) *string` where `TipContext{ ChildName string; ChildAge *int; WeekNumber int; Letter, ConfusedWith string; Examples []string; AngkaAge int; Jumlah, Maks int }`.
  - Huruf context: if `bhFocus` over the 14-day window returns a pair → kind `huruf_confusion`, `{huruf}`=focus letter, `{tertukar}`=confused-with, `{contoh}` = up to 2 words from `liveSafeWords(tertukar)` (lower-case, joined ", "). Else if the child has any `bh_checks` in the window → kind `huruf_next_letter`, `{huruf}` = first letter A–Z with state `nearly`, else first letter with `found = 0` that has ≥ 1 live safe word; `{contoh}` = up to 2 words from `liveSafeWords(huruf)`. Else → kind `umum` only.
  - Angka context: kind `angka_age`, age = header `age`, `{jumlah}` = last element of `weak_counts` if any, else `range.max`; `{maks}` = `range.max`.
  - Candidates: `status='live'` rows with matching `feature` and `rule_kind`; letter filter: `huruf_confusion` rows with 2 letters match only the exact pair (order-insensitive), with 0 letters match any; `huruf_next_letter` rows with 1 letter match only that letter; `angka_age` rows with `age` match only that age, `NULL` any; child age within `[min_age, max_age]` (NULL bound = open; unknown child age ignores bounds). Drop rows whose text contains `{contoh}` when `Examples` is empty.
  - Order: specific rows (letters/age set) before generic; within the best group sort by `id` and pick `index = WeekNumber % len`. No match → same procedure with `feature='umum', rule_kind='umum'`. Still none → built-in default: confusion `"{nama} sering tertukar {huruf_kecil} dan {tertukar_kecil}. Ajak ia mengucapkan bunyi keduanya bergantian."`, next letter `"Minggu depan, ajak {nama} berburu benda berawalan {huruf} di rumah."`, angka `"Saat makan, ajak {nama} menghitung {jumlah} sendok sambil menyentuhnya satu per satu."`, umum `"Ajak {nama} bercerita tentang permainan favoritnya minggu ini."`.
  - Render: `{nama}`, `{huruf}` (upper), `{huruf_kecil}`, `{tertukar}`, `{tertukar_kecil}`, `{contoh}`, `{jumlah}`, `{maks}`.
  - `AllowedPlaceholders(feature, rule)`: all → `{nama}`; `huruf_confusion` → + `{huruf} {huruf_kecil} {tertukar} {tertukar_kecil} {contoh}`; `huruf_next_letter` → + `{huruf} {huruf_kecil} {contoh}`; `angka_age` → + `{jumlah} {maks}`; `umum` → only `{nama}`. Used by admin validation (1.13).

- [x] 1.11 Notification preferences and summary link (`services/notification_service.go`, `handlers/notification_handler.go`):
  - `GET /notifications/preferences` → `{"data":{"weekly_summary":true}}` (no row = true).
  - `PATCH /notifications/preferences` body `{"weekly_summary":false}` (missing field → 400 `INVALID_REQUEST`) → upsert; set `weekly_summary_changed_at = now` only when the value changes; respond with the stored value.
  - In `SendToUser`, after inserting the notification row, copy `msg.Data` (never mutate the caller's map) and set `notification_id` to the row id when `msg.Data` is non-nil, so the app can mark it read.

- [x] 1.12 Summary job and purge (`services/report_summary.go`, `main.go`):
  - `func (s *ReportService) RunSummary(now time.Time) (sent, skipped, failed int, err error)`: return at once unless `FeatureFlagService.IsEnabled("report_v1")` is true and `now` in WIB is Sunday with hour ≥ 19. `week = ParseReportWeek("", now)`.
  - Candidates (batches of 500, ordered by parent id): `SELECT DISTINCT c.parent_id FROM children c JOIN parents p ON p.id = c.parent_id WHERE c.is_deleted = false AND p.is_deleted = false AND (EXISTS play_events in week OR EXISTS bh_checks in week OR EXISTS angka_question_results in week OR EXISTS angka_tracing_progress in week OR EXISTS letter_progress updated in week) AND NOT EXISTS (SELECT 1 FROM report_summary_log l WHERE l.user_id = c.parent_id AND l.week_start = <week.From date>)`.
  - Per parent: `INSERT INTO report_summary_log (user_id, week_start, status) VALUES (?, ?, 'pending') ON CONFLICT DO NOTHING`; continue only when `RowsAffected == 1`. Preference off → `skipped_off`. Children (not deleted, `ORDER BY created_at, id`) with `weeklyNumbers(...).has_activity` → none: `skipped_empty`. Else build the push (copy below), `SendToUser(userID, "weekly_summary", msg)`; error → `failed`; else `sent` with `delivered`, `failed`, `notification_id`, `children_count`, `sent_at`.
  - Push copy (title always `Ringkasan minggu ini`), one active child with `m` minutes, `f` found, `d` active days:
    - `m > 0 && f > 0`: `{nama} main {m} menit minggu ini dan menemukan {f} benda.`
    - `m > 0 && f == 0`: `{nama} main {m} menit minggu ini, {d} hari aktif.`
    - `m == 0 && f > 0`: `{nama} menemukan {f} benda minggu ini, {d} hari aktif.`
    - otherwise: `{nama} belajar {d} hari minggu ini. Lihat perkembangannya.`
    - two active children: `Laporan belajar {nama1} dan {nama2} minggu ini sudah siap.`; three or more: `Laporan belajar {nama1}, {nama2} dan {k} anak lainnya minggu ini sudah siap.` (`k` = rest).
    - `Data`: `{"link_type":"report","link_id":"<first active child id>","week":"<ISO week>"}` (+ `notification_id` added by 1.11). `AndroidChannelID` empty (default channel).
  - Templates live in one `var summaryTemplates` map; a test renders all of them.
  - `main.go`: `startReportJobs(reg)`: goroutine ticker every 15 min calling `RunSummary(time.Now())` (log counts with `slog.Info("report summary", "sent", …)`); a daily ticker (and once at startup) running `DELETE FROM play_events WHERE received_at < now() - interval '120 days'` (`slog.Info` with the count).

- [x] 1.13 Admin `services/report_admin_service.go`, `handlers/admin_report_handler.go` (under the existing `admin` group with `AdminAuthMiddleware`):
  - `GET /admin/report/tips?feature=huruf|angka|umum&status=draft|review|live` → `{"data":{"tips":[Tip],"total":n}}`, ordered by feature, rule, id. `Tip` = `{"id":1,"feature":"huruf","rule":"huruf_confusion","letters":["B","D"],"age":null,"text":"…","min_age":null,"max_age":null,"status":"live","reviewed_by":"<admin name or null>","reviewed_at":"…|null","updated_at":"…"}`.
  - `POST /admin/report/tips` (create) and `PUT /admin/report/tips/:id` (update, 404 `TIP_NOT_FOUND`), body = Tip without id/reviewed/updated. Validation → 422 `{"error":"…","code":"VALIDATION_FAILED","field":"<field>"}` (same shape as `handlers/admin_bh_handler.go`): `feature` in set; `rule` compatible (`huruf` → `huruf_confusion|huruf_next_letter`, `angka` → `angka_age`, `umum` → `umum`); `letters` upper-case A–Z, distinct, count 0 or 2 for `huruf_confusion`, 0 or 1 for `huruf_next_letter`, 0 otherwise; `age` only for `angka_age` (3–6 or null); `text` 10–280 chars and every `{…}` token in `AllowedPlaceholders`; `min_age`/`max_age` 2–8 and min ≤ max.
  - Status `live` (new or unchanged-from-live edits included) needs the publisher role, read from the DB per request like `AdminBhHandler.publisher` → else 403 `{"code":"PUBLISHER_REQUIRED"}`. Setting `live` sets `reviewed_by`/`reviewed_at`; any edit of a live tip's text by a publisher refreshes them; an editor saving a live tip must change status to `draft` or `review` (else 403).
  - Audit every create/update: `AuditService.Record(tx, adminID, "report_tip.create"|"report_tip.update", "report_tip", id, before, after)`.
  - `GET /admin/report/health?days=7|30` (other values → 400) → 
    ```json
    {"data":{"days":7,
      "events":[{"day":"2026-12-01","received":1203,"late":14,"rejected":2}],
      "summaries":[{"week_start":"2026-11-23","sent":800,"skipped_off":20,"skipped_empty":0,"failed":3,"opened":310}],
      "summary_off_users":57,"summary_turned_off":9}}
    ```
    `events`: one row per WIB day in the period from `play_events.received_at` (`late` = `received_at − started_at > 24h`), `rejected` from the Redis counters (0 when missing). `summaries`: weeks whose `week_start` is in the period plus the latest one; `opened` = rows joined to `notifications` by `notification_id` with `is_read = true`. `summary_off_users` = preferences with `weekly_summary=false`; `summary_turned_off` = those with `weekly_summary_changed_at` inside the period.
  - `GET /admin/users/:id/report-state` → `{"data":{"week":"2026-W49","children":[{"index":1,"age_years":4,"last_activity_at":"…|null","minutes":42,"active_days":5,"found":9,"angka_answers":31}]}}` — children of that parent ordered by `created_at, id`; **no names, ids, words or photos**; `last_activity_at` = max timestamp across the activity sources; numbers from `weeklyNumbers` (current week) plus `COUNT(*)` of `angka_question_results` in the week. 404 when the user does not exist.

- [x] 1.14 Account deletion (`services/account_deletion_service.go`): inside the transaction, before deleting children delete `play_events WHERE child_id IN childIDs`; with the other user-keyed rows delete `notification_preferences` and `report_summary_log` (`user_id`).

- [x] 1.15 Wiring:
  - `handlers/report_handler.go`: `Weekly`, `Huruf`, `Angka`, `IngestPlayEvents` (use `childParam` from `handlers/huruf_handler.go`; map `ErrChildNotFound` → 404 `CHILD_NOT_FOUND`, `ErrInvalidWeek` → 400 `INVALID_WEEK`).
  - `routes/router.go`, next to the Berburu Huruf block:
    ```go
    reportHandler := handlers.NewReportHandler(reg.ReportService)
    report := r.Group("/children/:childId/report")
    report.Use(middlewares.JWTAuthMiddleware(rdb))
    {
        report.GET("", reportHandler.Weekly)
        report.GET("/huruf", reportHandler.Huruf)
        report.GET("/angka", reportHandler.Angka)
    }
    r.POST("/children/:childId/play-events", middlewares.JWTAuthMiddleware(rdb),
        middlewares.RateLimitMiddleware(rdb, "play-events", 60, time.Minute), reportHandler.IngestPlayEvents)
    ```
    plus `notif.GET("/preferences", …)`, `notif.PATCH("/preferences", …)` and the four admin routes.
  - `registry/registry.go`: `ReportService *services.ReportService` (built after `BhService`/`AngkaService`), `ReportAdminService`.
  - `openapi.yaml`: every new path with request/response schemas above (the contract test fails otherwise). Then copy the file to `../arunika_app_bh/test/contract/openapi.yaml` and `../arunika-backoffice/src/test/contract/openapi.yaml`.

- [x] 1.16 Backend tests (keep `gofmt -l .` clean; coverage must not drop):
  - `services/report_week_test.go`: "" → current week; `2026-W47` → From `2026-11-16T00:00+07:00`, To `2026-11-23T00:00+07:00`; `2026-W53` invalid (2026 has 52 weeks), `2020-W53` valid when within range of a fake `now`; future week → `ErrInvalidWeek`; 12 weeks back → error, 11 back → ok; Sunday 23:30 WIB and Monday 00:10 WIB pick different weeks; `Prev`/`Next` nil at the edges.
  - `services/report_events_test.go` (pure validation function): every reject reason; 200-item limit; local_day for `2026-11-22T23:30:00Z` = `2026-11-23`.
  - `services/report_tips_test.go`: specific beats generic; exact pair match is order-insensitive; age bounds; week rotation picks `WeekNumber % n`; `{contoh}` rows skipped without examples; fallback to `umum` then built-in default; rendering of every placeholder; `AllowedPlaceholders` rejects `{tertukar}` for `huruf_next_letter` and anything but `{nama}` for `umum`.
  - `services/report_summary_test.go`: template selection for the 4 single-child cases and 2/3-children cases; every rendered template contains at most two digits groups and matches none of `(?i)kg|cm|tinggi|berat|foto|bahaya|wajah`; `RunSummary` does nothing at Sunday 18:59 WIB or with the flag off; runs at 19:00.
  - `tests/api/report_test.go` (Docker suite, fixtures `NewUser`/`FreshDB`):
    - Ingest: accepted/duplicate/rejected counts; re-posting the same batch → all duplicates; another parent's child → 404.
    - **Parity (LP32):** seed one week (play events on 2 devices, BH checks incl. one reported, Angka results, tracing) → `/report.weekly.found` == `/report/huruf.totals.found` == the `{f}` in the summary body; `/report.weekly.minutes` == sum of device minutes == `{m}` in the summary body; Huruf card `strong_letters` == count of `strong` in `/report/huruf.mastery`; Angka card range == `/report/angka.header.range`; the BH old endpoint `found` equals the new one.
    - **Replay:** the same events posted shuffled, duplicated and in two batches (one "late", `started_at` 3 days earlier) give identical `/report` JSON (ignoring `generated_at`).
    - **Premium cut (LP35)**, table test: free `/report/huruf` lacks `window, mastery, goals, tip`; free `/report/angka` lacks `per_count, weak_counts, per_method, digits, tip`; free `/report` features have `tip: null, tip_locked: true`; premium has all keys. Old `/angka/report` free → empty lists and `full:false`.
    - Feature visibility: never used → no card; used 20 days ago → card with `played_this_week:false`; used 30 days ago → no card.
    - Week param: `INVALID_WEEK` cases; `prev_week`/`next_week`.
    - Summary: Sunday 19:05 WIB run sends one notification with `link_type=report`; a second run sends nothing; preference off → `skipped_off` and no notification row; a parent with no activity gets no log row.
    - Preferences GET default true; PATCH false then GET false.
    - Admin: editor creating a `live` tip → 403; publisher → 200 with `reviewed_by`; placeholder `{tinggi}` → 422 field `text`; health shape; report-state contains no `name` key anywhere.
    - Account deletion removes `play_events`, `notification_preferences`, `report_summary_log` rows.
  - Run `make fmt`, `go vet ./...`, `make test-fast` (unit suites without Docker: `go test ./handlers/... ./services/... ./middlewares/... ./utils/... ./routes/...`).

## 2. Backoffice (`arunika-backoffice`)

- [x] 2.1 `src/api/report.ts`: types `ReportTipFeature = 'huruf'|'angka'|'umum'`, `ReportTipRule = 'huruf_confusion'|'huruf_next_letter'|'angka_age'|'umum'`, `ReportTipStatus = 'draft'|'review'|'live'`, `ReportTip`, `ReportTipInput`, `ReportHealth`, `ChildReportState`; functions `listReportTips(params)`, `createReportTip(input)`, `updateReportTip(id, input)`, `getReportHealth(days: 7|30)`, `getUserReportState(userId)` against the paths in 1.13.
- [x] 2.2 `src/pages/report/reportUtils.ts`: labels and pure helpers (unit-tested):
  - Feature: `huruf` "Huruf", `angka` "Angka", `umum` "Umum".
  - Rule: `huruf_confusion` "Huruf sering tertukar", `huruf_next_letter` "Huruf berikutnya", `angka_age` "Kelompok usia Angka", `umum` "Umum (cadangan)".
  - Status chips: `draft` "Draf" (grey), `review` "Perlu tinjauan" (gold), `live` "Aktif" (green).
  - `allowedPlaceholders(rule)` mirroring 1.10; `findUnknownPlaceholders(text, rule)`; `previewTip(text)` with sample values `nama=hamiz, huruf=B, huruf_kecil=b, tertukar=D, tertukar_kecil=d, contoh="dompet, daun", jumlah=5, maks=10`.
- [x] 2.3 `src/pages/report/SaranMingguanPage.tsx` (route `/report/tips`): title "Saran mingguan", subtitle "Saran untuk orang tua di laporan Tumbuh › Belajar. Saran baru aktif setelah ditinjau guru PAUD."; segmented filter "Semua | Huruf | Angka | Umum"; status Select "Semua status"; button "+ Saran baru"; antd Table columns "Fitur", "Pemicu", "Huruf / usia" (letters joined "–", or "Usia {n}", or "Semua"), "Saran" (ellipsis, 2 lines), "Usia anak" ("{min}–{max} th" or "Semua"), "Status", "Diperbarui" (`DD MMM YYYY`). Clicking a row opens the editor.
- [x] 2.4 `src/pages/report/TipEditor.tsx` (antd `Drawer`, width 480, title "Edit saran" / "Saran baru"): fields "Fitur" (Select), "Pemicu" (Select limited by Fitur), "Pasangan huruf" (two letter Selects A–Z, optional, only for `huruf_confusion`), "Huruf" (one Select, optional, only for `huruf_next_letter`), "Kelompok usia" (Select "Semua", 3, 4, 5, "6+", only for `angka_age`), "Teks saran" (TextArea, `maxLength` 280, `showCount`), help text "Bisa memakai: {placeholders}" listing `allowedPlaceholders`, live "Pratinjau" box (bg `#FBF6F0`, radius 12) showing `previewTip`, inline error "Penanda tidak dikenal: {x}" for unknown placeholders (blocks save), "Usia anak" min/max InputNumber 2–8 (optional), "Status" Select. Saving with status "Aktif" first shows `Modal.confirm` title "Aktifkan saran ini?" content "Pastikan saran ini sudah ditinjau guru PAUD." okText "Aktifkan". Server 403 → message "Hanya publisher yang bisa mengaktifkan saran."; 422 → error on the named field. Buttons "Simpan" (orange accent) and "Batal".
- [x] 2.5 `src/pages/report/KesehatanLaporanPage.tsx` (route `/report/health`): title "Kesehatan laporan"; tabs "7 hari" / "30 hari"; tiles "Kejadian diterima", "Terlambat > 24 jam", "Ditolak", "Ringkasan terkirim" (latest week), "Dibuka" (latest week, with % of sent), "Dimatikan" (`summary_turned_off`, with "{summary_off_users} total mati"). Warning colour (`#B3261E` text, `#FBE3E1` bg) on "Ringkasan terkirim" when `failed / (sent + failed) > 2%`, and on "Dimatikan" when `summary_turned_off / sent > 15%` (amber `#8A5A00` on `#FFF3D1`). Tables "Per hari" (Tanggal, Diterima, Terlambat, Ditolak) and "Ringkasan Minggu" (Minggu mulai, Terkirim, Dimatikan, Kosong, Gagal, Dibuka). Note text: "Hanya angka. Tidak ada nama anak, foto, atau isi permainan."
- [x] 2.6 `src/pages/users/ChildReportState.tsx` rendered in `UserDetailPage.tsx` as a card "Laporan anak" listing "Anak {index}" ("{age} th" when known): "Aktivitas terakhir" (`DD MMM YYYY HH:mm` or "Belum ada"), "Menit main minggu ini", "Hari aktif", "Benda ditemukan", "Jawaban Angka". Empty: "Belum ada anak.".
- [x] 2.7 `src/App.tsx` routes `report/tips`, `report/health`; `src/components/AppLayout.tsx` menu group `{ key: 'report', icon: <LineChartOutlined />, label: 'Laporan Orang Tua', children: [{ key: '/report/tips', icon: <BulbOutlined />, label: 'Saran mingguan' }, { key: '/report/health', icon: <DashboardOutlined />, label: 'Kesehatan laporan' }] }` after "Berburu Huruf"; add `'report'` to `defaultOpenKeys`.
- [x] 2.8 Tests with `axios-mock-adapter`: `src/test/api/report.test.ts` (paths and params), `src/test/pages/ReportPages.test.tsx` (filter by feature calls `?feature=huruf`; editor hides letter fields for Angka; unknown placeholder blocks save; Aktif shows the confirm; 403 shows the publisher message; health warning colours at 2.1% failed and 16% turned off; ChildReportState shows "Anak 1" and no name), `reportUtils` unit tests; `src/test/contract/apiPaths.test.ts` passes with the new openapi. Run `npm run lint`, `npx tsc -b --noEmit`, `make test-fast`; keep `coverage-baseline.json` and `bundle-baseline.json`.

## 3. App (`arunika_app_bh`)

Design tokens for this section (from the design canvas; add as `ReportColors` in `lib/features/report/ui/report_colors.dart`):
| Token | Hex | Use |
|---|---|---|
| `page` | `#FBF6F0` | page bg (= `AppColors.warmPage`) |
| `ink` | `#231F1C` | primary text, selected letter ring |
| `muted` | `#6B6158` | secondary text, section labels |
| `segmentBg` | `#EFE7DE` | segmented control track |
| `weeklyBg` / `weeklyLabel` / `weeklyText` | `#FFF3D1` / `#6B5320` / `#4A3A10` | weekly card |
| `hurufTint` / `hurufInk` | `#DDF3F1` / `#0B6B64` | Huruf card, tip box, "benda ditemukan" tile (label `#2C5A56`) |
| `angkaTint` / `angkaInk` | `#E3EEFA` / `#33506E` | Angka card, "kata disusun" & "hari aktif" tiles |
| `peach` / `peachText` | `#FDEBDD` / `#6B4A33` | "huruf awal dikenali" tile |
| `lockBg` / `lockText` | `#FDEBDD` / `#9A4410` | Premium lock banners |
| `track` | `#F1EBE4` | progress track |
| `tipText` / `tipLocked` | `#4A423C` / `#9A8E83` | card tip line |
| `strong` / `strongText` | `#1C8A55` / `#FFFFFF` | Lancar |
| `nearly` / `nearlyText` | `#F4B63F` / `#3A2A00` | Sedang belajar |
| `practice` / `practiceText` | `#EFEAE4` / `#857A70` | Belum (legend swatch `#E6DDD3`) |
| `goalDone` / `goalProgress` / `goalNone` | `#1C8A55` / `#C8901A` / `#B9AFA4` | PAUD goal marks ✓ … ○ |
| `link` | `#B8520F` | "Lihat perkembangan" |
| `danger` | `#B3261E` | "Hapus foto" |
Card shadow `BoxShadow(color: Color(0x143C2814), blurRadius: 18, offset: Offset(0, 6))` (rgba(60,40,20,0.08)). Radii: weekly card 24, feature cards 22, sections 22, tiles 14–18, icon box 12, letter tile 10, buttons/back 14. Poppins via existing `AppTextStyles`, weights ≤ 700. Tap targets ≥ 44 px.

- [x] 3.1 Flag and paths:
  - `lib/core/feature_flags/feature_flags_notifier.dart`: `FeatureFlag.reportV1 = 'report_v1'` (comment "Laporan Orang Tua: Tumbuh › Belajar, Beranda "Minggu ini", play-time tracking. Off unless enabled."), add to `failClosed`, getter `reportEnabled`.
  - `lib/constants/api_paths.dart`: `report(childId)` → `/children/$childId/report`, `reportHuruf(childId)`, `reportAngka(childId)`, `playEvents(childId)` → `/children/$childId/play-events`, `notificationPreferences = '/notifications/preferences'`, `notificationRead(id)` → `/notifications/$id/read` (if not already present). Add them to `test/contract/api_paths_contract_test.dart`'s checked list.
- [x] 3.2 Data layer `lib/features/report/data/`:
  - `report_models.dart`: `LearningReport` (`child`, `week`, `from`, `to`, `isCurrent`, `prevWeek?`, `nextWeek?`, `generatedAt`, `premium`, `weekly`, `features`), `WeeklyNumbers`, `DeviceMinutes{id, kind, minutes}`, `FeatureCard` (`feature`, `playedThisWeek`, `strongLetters?`, `totalLetters?`, `range?`, `levelsDone?`, `levelsTotal?`, `tip?`, `tipLocked`), `HurufReport` (`totals`, `window?`, `mastery?` list of `LetterMastery{letter, state, found, built, attempts, words, confusions}`, `goals?`, `tip?`, `tipLocked`), `AngkaWeekReport` (`header`, `perCount?`, `weakCounts?`, `perMethod?`, `digits?`, `tip?`, `tipLocked`); enum `ReportState { strong, nearly, practice }`. Missing Premium keys parse to `null`, never throw. `toJson` for caching.
  - `report_api.dart` (Dio from the locator, like `bh_api.dart`): `weekly(childId, {week})`, `huruf(childId, {week})`, `angka(childId, {week})`, `postPlayEvents(childId, events)`, `preferences()`, `setWeeklySummary(bool)`.
  - `report_cache.dart`: `shared_preferences` JSON, key `report_cache_v1:<childId>:<week>` storing `{savedAt, json}`; keep the newest 12 keys (delete older); `current` week also stored under `<childId>:current`.
  - `report_repository.dart`: `loadWeekly(childId, week)` → on success cache and return `(report, offline:false)`; on `DioException` without response return cached `(report, offline:true, savedAt)` or rethrow `ReportUnavailableException`. Before loading the weekly report call `PlayTimeTracker.flush()` (best-effort, 3 s timeout).
- [x] 3.3 Play time `lib/features/report/data/play_time_tracker.dart` + `play_event_queue.dart`:
  - `PlayTimeTracker` (singleton in `lib/di/locator.dart`; implements `WidgetsBindingObserver`): `enter(String feature)` pushes onto a stack and starts timing the top feature (closing the previous top's segment); `exit(String feature)` closes the segment and pops, resuming the new top; lifecycle `paused/inactive/hidden` closes the open segment, `resumed` reopens it and calls `flush()`. A closed segment shorter than 5 s is dropped; longer than 3,600 s is split into 3,600 s chunks (each its own event id, consecutive `started_at`). No-op unless `FeatureFlagsNotifier.reportEnabled` and logged in; child = `GrowthCubit.firstChildId()` (resolved at segment close; skip when null).
  - Event JSON as in 1.4: `id` = `bhUuid()` (reuse from `lib/features/berburu_huruf/data/bh_repository.dart`, or move it to `lib/core/utils/uuid.dart` and re-export), `device_id` = UUID stored once in `shared_preferences` key `report_device_id`, `device_kind` = `tablet` when the first `PlatformDispatcher.views` logical shortest side ≥ 600, else `phone`, `started_at` ISO 8601 with offset.
  - `PlayEventQueue`: `shared_preferences` key `report_play_events_v1` (list of `{child_id, event}`), cap 2,000 (drop oldest). `flush()`: one in-flight at a time; group by child; POST in chunks of 200; remove ids returned as accepted, duplicate or rejected (accepted = sent minus duplicates minus rejected); keep everything on network/5xx errors; drop the batch on 404 (child gone).
  - `lib/features/report/ui/play_time_scope.dart`: `PlayTimeScope({required String feature, required Widget child})` StatefulWidget calling `enter` in `initState` and `exit` in `dispose`.
  - Wrap: in `lib/presentation/screens/belajar/belajar_tab.dart` the destination builders `kartuAr` → `kartu_ar`, `dongeng` → `dongeng`, `huruf` (list and detail) → `huruf`, `angka` (screen and question) → `angka`; in `lib/features/berburu_huruf/ui/` wrap the mission, camera, susun and kamus screens with `berburu_huruf` (where `bhRoute` builds them); the `/dongeng-player` route builder in `app_router.dart` → `dongeng`. Nested scopes resolve to the innermost feature.
- [x] 3.4 State `lib/features/report/bloc/`:
  - `learning_report_cubit.dart`: `LearningReportCubit(repository, api, enabled: () => loggedIn && flags.reportEnabled, trigger: Listenable)`. State `{status: hidden|loading|ready|offline|empty|error, report?, week? (null = current), savedAt?, weeklySummary (bool?, null until loaded), childName}`. Methods `load()`, `showWeek(String? isoWeek)`, `previousWeek()` (uses `report.prevWeek`), `nextWeek()` (uses `report.nextWeek`, `null` → current), `setWeeklySummary(bool)` (optimistic; reverts and emits a one-shot error on failure). `empty` = ready with `features.isEmpty && !weekly.hasActivity`. Provided at shell level in `app_router.dart` next to `GrowthCubit` so Tumbuh and Beranda share it.
  - `feature_report_cubit.dart`: generic `FeatureReportCubit<T>(Future<T> Function() load)` with states `loading|ready(T)|error`, used for Huruf and Angka.
- [x] 3.5 Tumbuh shell:
  - New `lib/features/report/ui/tumbuh_screen.dart` `TumbuhScreen`: header row `Tumbuh` (24, w700) + child chip (white pill, shadow, 32 px circle avatar with the child's initial on `#F3E3D3`, name 14 w700; no dropdown). Under it the segmented control (track `segmentBg`, radius 16, padding 4; segments height 40, radius 12, 14 w600; selected white with shadow `0 2 6 rgba(60,40,20,0.12)`) with `Pertumbuhan` and `Belajar`, shown only when both `growth_tracking` and `report_v1` are on; otherwise only the enabled one without the control. Default segment Belajar when `report_v1` is on. `Pertumbuhan` = existing `GrowthScreen` body (refactor `GrowthScreen` to accept `showHeader:false` so its "Tumbuh Kembang" title stays inside the segment and no double scaffold appears).
  - `main_shell.dart`: rename `growthScreen` → `tumbuhScreen`; Tumbuh visible when logged in and (`growthTrackingEnabled || reportEnabled`); add `openTumbuh({TumbuhSegment segment = TumbuhSegment.belajar, String? week})` that switches tab, selects the segment and calls `LearningReportCubit.showWeek(week)`.
  - `app_router.dart`: pass `TumbuhScreen()`; `onTabChanged` for Tumbuh also calls `context.read<LearningReportCubit>().load()`.
  - Remove the unused `BelajarReportCard` from `angka_report_screen.dart`.
- [x] 3.6 Belajar segment `lib/features/report/ui/belajar_report_view.dart` (design FmTumbuh, exact copy):
  - Week stepping: two chevron icon buttons (44 px; semantics `Minggu sebelumnya` / `Minggu berikutnya`) at the right end of the weekly card's title row; `‹` disabled when `prevWeek` is null, `›` disabled on the current week.
  - Weekly card (`weeklyBg`, radius 24, padding 18, gap 10): title (16 w700) `Minggu ini · 11–17 Nov` for the current week, `Minggu lalu · 4–10 Nov` for the previous one, `4–10 Nov` for older; across months `28 Okt – 3 Nov`; across years `29 Des – 4 Jan`. Month abbreviations hardcoded: Jan Feb Mar Apr Mei Jun Jul Agu Sep Okt Nov Des. Under it (12, `muted`) `Diperbarui {HH.mm}` from `generatedAt` in local time; offline: `Diperbarui {d MMM}, {HH.mm} · offline`.
  - Three tiles (value 24 w700, label 12 `weeklyLabel`): `{minutes}` + ` mnt` (13) with label `waktu main · +{n}` / `waktu main · −{n}` / `waktu main · sama` (only `waktu main` when `minutesPrev` is null); `{activeDays}` with `hari aktif dari 7`; `{devices.length}` with `perangkat`.
  - Sentence (13/19 `weeklyText`): `Paling suka: **{favourite name}**. ` + device part. Favourite names: `berburu_huruf` Berburu Huruf, `huruf` Belajar Huruf, `angka` Belajar Angka, `dongeng` Dongeng, `kartu_ar` Kartu AR. Device part: 1 device `Dimainkan di {A} ({m} mnt).`; 2 `Dimainkan di {A} ({m} mnt) dan {B} ({m} mnt).`; 3+ `Dimainkan di {A} ({m} mnt), {B} ({m} mnt) dan {C} ({m} mnt).` Device labels: own device (id = `report_device_id`) `HP ini` / `Tablet ini`; others `HP` / `Tablet`, numbered `HP 2`, `HP 3` when a label repeats (in list order). No favourite → omit the first sentence.
  - Minute-start note (12 `weeklyLabel`): when `minutesSince` is null → `Waktu main dihitung setelah aplikasi diperbarui.`; when `minutesSince` is after `from` → `Waktu main mulai dihitung {d MMM}.`
  - No activity at all → replace the sentence with `Belum ada kegiatan belajar minggu ini.`
  - Section label `PERKEMBANGAN BELAJAR` (13 w700, letter-spacing 0.4, `muted`).
  - Feature card per `features` item (white, radius 22, padding 14×16, shadow, gap 8): icon box 40 radius 12 (Huruf `Bb` on `hurufTint`/`hurufInk`; Angka `12` on `angkaTint`/`angkaInk`, 15 w700), name (15 w700) `Huruf` / `Angka`, subtitle (12 `muted`), right value (13 w700 ink colour), progress bar 8 px (`track`, fill ink colour), tip line (12/18).
    - Huruf: subtitle `{n} dari 26 huruf lancar`, value `{n}/26`, progress `n/26`.
    - Angka: subtitle `Menghitung sampai {max}` (min ≤ 1) or `Menghitung {min} sampai {max}`, value `{min}–{max}`, progress `levelsDone/levelsTotal` (0 when total 0).
    - `playedThisWeek == false` → subtitle `Belum dimainkan minggu ini`.
    - Tip: premium with tip → tip text (`tipText`); premium without tip → no line; `tipLocked` → `Saran tersedia di Akses Premium` (`tipLocked` colour).
    - Tap Huruf → push `ParentalGateGuard(child: HurufReportScreen(week: report.week))`; tap Angka → push `AngkaReportScreen(week: report.week)`.
  - Free banner (only when `!premium` and features non-empty): `lockBg` radius 18, lock icon 20, text 13/19 `lockText`: `**Detail per huruf dan angka, serta saran mingguan** ada di Akses Premium.`; tap → `context.push('/premium')` (already behind `ParentalGateGuard`).
  - Summary switch row (white card, radius 18): title `Ringkasan setiap Minggu 19.00`, subtitle `Notifikasi singkat berisi waktu main dan benda yang ditemukan.`, trailing `Switch`. Toggle snackbars: on `Ringkasan mingguan dinyalakan.`, off `Ringkasan mingguan dimatikan.`, failure `Pengaturan belum tersimpan. Coba lagi.`
  - Never-played state (`features` empty and `weekly.hasActivity` false), shown below the weekly card: text `Laporan muncul setelah {nama} bermain Huruf atau Angka.` + button (52 px, `AppColors.ctaRust`) `Buka Belajar` → `switchTab(MainShellTab.belajar)`.
  - Error without cache: `ErrorRetryView(message: 'Laporan belum bisa dimuat.')`. Pull-to-refresh reloads.
- [x] 3.7 Huruf detail `lib/features/report/ui/huruf_report_screen.dart` (design BhLaporan):
  - `HurufReportScreen({String? week})`, loads `/report/huruf` through `FeatureReportCubit<HurufReport>`.
  - Header: back button (44, white, radius 14, shadow, semantics `Kembali`), 44 px avatar circle, title `Laporan huruf {nama}` (19/26 w700), subtitle `Untuk Ayah Bunda · {11–17 Nov}` (12 `muted`).
  - Totals (3 tiles, radius 18, padding 12, number 22 w700, label 12/16): `{found}` `benda ditemukan` (`hurufTint`, label `#2C5A56`); `{letters_recognised}` `huruf awal dikenali` (`peach`, `peachText`); `{built}` `kata disusun sendiri` (`angkaTint`, `angkaInk`).
  - Free: lock card (`lockBg`, `lockText`, radius 22) `**Penguasaan huruf, tujuan PAUD, dan saran minggu depan** ada di Akses Premium.` + button `Lihat Akses Premium` → `/premium`.
  - Premium "Penguasaan huruf" section (white, radius 22, shadow): title 15 w700, hint `ketuk huruf untuk detail` (11 `muted`); 7-column grid of 26 tiles (height 40, radius 10, 15 w700, colours by state; selected letter has a 2 px `ink` ring; semantics `Huruf {L}, {Lancar|Sedang belajar|Belum}`); legend `Lancar` · `Sedang belajar` · `Belum`; detail box (`page` bg, radius 14, 13/19, `liveRegion`). Initial selection: first `strong` letter, else first letter with checks, else `A`. Detail text built as: `Huruf {L}: {lancar|sedang belajar|belum}.` + (found > 0 ? ` {found} benda ditemukan ({words joined ", "}).` : attempts > 0 ? ` Mencoba {attempts} kali, belum menemukan benda.` : '') + (built > 0 ? ` {built} kata disusun sendiri.` : '') + for each confusion ` Pernah tertukar dengan {X} {satu kali | n kali}.` Example: `Huruf B: lancar. 3 benda ditemukan (bantal, bola, buku). 2 kata disusun sendiri. Pernah tertukar dengan D satu kali.`
  - Premium "Sesuai tujuan PAUD" section (white, radius 22, 13/19): rows with mark (`✓` `goalDone` for done, `…` `goalProgress` for progress, `○` `goalNone` for not started) and text: `bentuk_nama_huruf` `Mengenal bentuk dan nama huruf`, `bunyi_awal` `Mengenal bunyi awal kata benda di sekitar`, `suku_kata` `Memecah kata menjadi suku kata`, `susun_huruf` `Menyusun huruf menjadi kata`; suffix for progress ` (level {level}, {progress}%)`, for not started with a level ` (level {level}, belum mulai)`; none for done or `bentuk_nama_huruf`.
  - Premium tip section (`hurufTint`, radius 22): title `Saran minggu depan` (15 w700 `hurufInk`), text 13/19 `#2C5A56`; hidden when `tip` null.
  - "Pengaturan" section (only when `bh_enabled` is on): extract the settings part of `LaporanScreen` into `lib/features/berburu_huruf/ui/huruf_settings_section.dart` `HurufSettingsSection({required BhRepository repository, required String childId, required String childName, required bool premium})` with the existing rows and copy (`Level awal` dropdown Bunyi huruf / Suku kata / Susun huruf; `Bahasa Inggris` switch; `Simpan foto Kamus` · `Di HP ini saja`; `Ekspor Kamus Rumahku (PDF)`; `Hapus foto` in `danger` with the existing dialog `Hapus semua foto Kamus?` / `Kata-katanya tetap ada. Foto tidak bisa kembali.` / `Batal` / `Hapus` and snackbar `Foto dihapus dari HP ini.`; export failure `Ekspor belum berhasil. Coba lagi saat online.`). Non-premium taps on Level or Bahasa Inggris and export 402 → `context.push('/premium')`.
  - Error: `Laporan butuh internet. Coba lagi nanti.` with retry.
  - Huruf hub (`lib/features/berburu_huruf/ui/hub_section.dart`): the `Laporan untuk orang tua` button now pushes `ParentalGateGuard(child: HurufReportScreen())`. Delete `lib/features/berburu_huruf/ui/laporan_screen.dart` and move its tests (`test/features/berburu_huruf/bh_screens_test.dart` cases) to the new screen/section tests.
- [x] 3.8 Angka detail (`lib/presentation/screens/angka/angka_report_screen.dart`, design AlLapor): constructor `AngkaReportScreen({String? week})`; load `/report/angka?week=` via `FeatureReportCubit<AngkaWeekReport>` (no longer through `AngkaCubit.report()`; child id = `GrowthCubit.firstChildId()`, name from the report's weekly cache or `AngkaCubit.state.childName`). Keep the existing layout and `AppStrings` copy; changes: days label `main minggu ini` for the current week and `main minggu itu` for past weeks (`AppStrings.angkaReportDaysPast`); per-count rows use the server `state`; tip text comes from the server (`AppStrings.angkaReportTipTitle` stays the title; remove `AppStrings.angkaReportTip`) and the tip card is hidden when `tip` is null; when `per_count` is absent (free) hide the per-count, cara menjawab, Tebalkan and tip cards and show the lock card `**Ketepatan per jumlah, cara menjawab, dan saran** ada di Akses Premium.` + `Lihat Akses Premium` → `/premium`. Tebalkan chips from `digits` (`done` → "rapi" style, else `belum dicoba`), header counter `AppStrings.angkaRapiProgress(done count)`.
- [x] 3.9 Beranda card `lib/features/report/ui/home_week_card.dart` (design FmBeranda), inserted in `new_home_screen.dart` right before `HomeGrowthCard`: hidden unless logged in, `report_v1` on and `LearningReportCubit` has a current-week report (no loading spinner on Beranda). White, radius 22, padding 16, shadow; row `Minggu ini` (15 w700) + `Lihat perkembangan` (12 w600 `link`, tap target ≥ 44 px) → `MainShell.shellKey.currentState?.openTumbuh()`. Three tiles (radius 14, padding 10, value 20 w700, label 11): `{found}` `benda ditemukan` (`hurufTint`, `#2C5A56`), `{activeDays}` `hari aktif` (`angkaTint`, `angkaInk`), `{minutes}` `menit main` (`weeklyBg`, `weeklyLabel`). Footer 12 `muted`: `Dimainkan di {labels joined: "A", "A dan B", "A, B dan C"}` (labels as 3.6, without minutes); omitted with no devices. No activity → tiles hidden and text `Belum ada kegiatan belajar minggu ini.` The whole card is tappable like the link.
- [x] 3.10 Push link:
  - `lib/services/push_link.dart`: `PushLinkType.report`; parse `link_type == 'report'` with `link_id` = child id; add fields `week` (from `data['week']`) and `notificationId` (from `data['notification_id']`).
  - `lib/services/push_notification_service.dart` `openLink`: `report` → `MainShell.shellKey.currentState?.openTumbuh(week: link.week)` (if the shell is not built yet, keep it pending like the others); when `notificationId` is set call `NotificationApi.markRead(id)` (add `markRead` to `lib/data/api/notification_api.dart` using `PATCH ApiPaths.notificationRead(id)` if missing), errors ignored. If the report is hidden (flag off) open Tumbuh anyway (it falls back to Pertumbuhan or Beranda when Tumbuh is hidden).
- [x] 3.11 Strings: put new copy in `lib/constants/app_strings.dart` under a `// Laporan Orang Tua` block (functions for templated strings), not inline.
- [x] 3.12 App tests (`flutter analyze`, `flutter test`; keep `coverage-baseline.json`). Implemented consolidated in `test/features/report/{report_logic,report_screens,report_api}_test.dart` and `test/helpers/fake_report.dart` instead of one file per item:
  - `test/features/report/report_models_test.dart`: free JSON without Premium keys parses with nulls; premium JSON round-trips through `toJson`.
  - `test/features/report/report_copy_test.dart`: week labels (`Minggu ini · 11–17 Nov`, `Minggu lalu · 4–10 Nov`, `28 Okt – 3 Nov`, `29 Des – 4 Jan`); minute delta `+8`/`−5`/`sama`/none; device sentence for 1, 2, 3 devices incl. `HP ini` and `HP 2`; Huruf letter detail text incl. the example above and `Mencoba 2 kali, belum menemukan benda.`; goal suffixes.
  - `test/features/report/learning_report_cubit_test.dart` (bloc_test): hidden when flag off; loading → ready; `previousWeek`/`nextWeek` request the right `week`; network error with cache → offline with `savedAt`; without cache → error; `setWeeklySummary` failure reverts.
  - `test/features/report/play_time_tracker_test.dart` (fake_async): enter/exit produces one event with the right seconds; nested scopes attribute time to the inner feature then resume the outer; paused stops the clock; < 5 s dropped; 7,300 s → 3 events (3600, 3600, 100); queue cap 2,000; flush removes accepted/duplicate/rejected and keeps all on a socket error; flag off → no events.
  - `test/features/report/belajar_report_view_test.dart`: free shows `Saran tersedia di Akses Premium` on both cards and the lock banner; premium shows tip text and no banner; `Belum dimainkan minggu ini`; never-played state with `Buka Belajar`; switch toggling calls the API.
  - `test/features/report/tumbuh_screen_test.dart`: segments shown only when both flags on; only Pertumbuhan when `report_v1` off; only Belajar when `growth_tracking` off; default Belajar.
  - `test/features/report/huruf_report_screen_test.dart`: free shows totals and the lock card, no grid; premium grid has 26 tiles, tapping B updates the detail text; settings section hidden when `bh_enabled` off.
  - `test/presentation/screens/angka/angka_screens_test.dart`: update the report tests for the new data source; free hides per-count and shows the lock card.
  - `test/features/report/home_week_card_test.dart`: hidden when flag off; numbers and footer; tap calls `openTumbuh`.
  - `test/services/push_link_test.dart` (or the existing push test): `{"link_type":"report","link_id":"c1","week":"2026-W47","notification_id":"n1"}` parses.
  - `test/contract/api_paths_contract_test.dart` passes with the copied `openapi.yaml`.

## 4. Wrap-up
- [x] 4.1 `openspec validate add-laporan-orang-tua --strict` (from `arunika_app_bh`).
- [x] 4.2 Run each repo's checks (backend `make test-fast`, backoffice `make test-fast` + lint + tsc, app `make analyze` + `make test-fast`); state in the PR what could not run locally.
- [x] 4.3 Commit on `feat/laporan-orang-tua` in each repo only when asked; do not push or merge without approval.
