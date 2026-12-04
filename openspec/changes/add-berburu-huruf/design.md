## Context
The RFC is written for a clean slate. The three repos already have most of the plumbing, and a few RFC choices clash with the project's constraints:

- **Akses Premium** is `user_subscriptions` + `EntitlementService.HasActiveSubscription` (from `add-belajar-huruf` D1). It is the `premium` entitlement the RFC talks about; no new product IDs.
- **Children** live in `children(parent_id)`. Child-scoped routes are `/children/:childId/...` with an ownership check (404), not `/v1/...` with a child in the body. The API has no `/v1` prefix.
- **Belajar navigation** is a nested `Navigator` in `BelajarTab` (`BelajarDestination`), not GoRouter sub-routes. Huruf and Angka already live there.
- **Backend hard constraint (CLAUDE.md):** "Never log or store child photos/faces." The RFC keeps a server copy for 24 h.
- **No Prometheus** in the backend; logs are `slog`.
- **No Drift/sqflite** in the app; persistence is `shared_preferences`, `path_provider` files and secure storage.
- **Media uploads** (`AssetService`, `POST /admin/assets`, R2/local drivers) exist and are reused for word audio and pictures.

## Goals / Non-Goals
- Goals: the full hunt loop (Misi → Kamera → Benar/Bukan/picker → Susun), Kamus Rumahku, parent report, paywall/quota, word bank and quality screens in the backoffice, free basic letters.
- Non-Goals: the 2-week spike itself (model choice, golden set of 500 photos), a custom-trained on-device model, store sandbox testing, Tanya Alam / Peta Petualangan hooks, alerting infrastructure, App Store billing.

## Decisions

### D1. Paths follow the codebase, not the RFC's `/v1/bh`
| RFC | Implemented |
| --- | --- |
| `GET /v1/bh/pack?since=` | `GET /bh/pack?since=` (JWT) |
| `POST /v1/bh/hunts` | `POST /children/:childId/bh/hunts` |
| `POST /v1/bh/checks/server` | `POST /children/:childId/bh/checks/server` (multipart) |
| `POST /v1/bh/checks` | `POST /children/:childId/bh/checks` |
| `POST /v1/bh/checks/:id/report` | `POST /children/:childId/bh/checks/:id/report` |
| `GET /v1/bh/kamus` | `GET /children/:childId/bh/kamus`, plus `PUT` to sync entries saved offline |
| `GET /v1/bh/report?week=` | `GET /children/:childId/bh/report?week=YYYY-Www` |
| — | `GET /children/:childId/bh/quota` (tier, remaining hunts, signed offline token) |
| — | `POST /children/:childId/bh/kamus/export` (server-side Premium check before the app builds the PDF) |
| `/admin/bh/words`, `/admin/bh/quality` | `GET/POST /admin/bh/words`, `PUT /admin/bh/words/:id`, `POST /admin/bh/words/import`, `GET /admin/bh/quality?days=` |

The parent JWT is the only JWT in the app (children have no accounts), so "parent JWT scope" is the normal JWT plus child ownership.

### D2. Data model
The RFC tables, plus what the flow needs:
- `bh_words` as in the RFC, plus `image_url TEXT`, `image_asset_id UUID` (the picker and hints need a picture), `updated_at`. `audio` JSONB holds `{word, syllables, en}` each as `{asset_id?, url?}`.
- `bh_hunts(id, child_id, letter, level, syllable, created_at)`; `bh_checks` gets `hunt_id` and `unmatched_labels TEXT[]` is not stored on the check but aggregated (below).
- `bh_hunt_quota(child_id, day DATE, hunt_id, PRIMARY KEY(child_id, day))` — the RFC's quota key, one row per counted free hunt.
- `bh_missing_labels(label, child_id, day, PRIMARY KEY(label, child_id, day))` feeds "Kata yang dicari tapi belum ada di bank" (count of distinct children).
- `bh_checks.actual_word_id` records what the child said it really was when reporting "bukan itu" (optional), feeding "Kata paling sering salah dikenali".
- `bh_pack_meta(id=1, version)` — the pack version, bumped in the same transaction as any word write that changes what devices receive. Each word's `pack_version` is the version at which it last changed.

### D3. Pack delivery
`GET /bh/pack` returns every `live` word (unsafe words included, flagged, without audio) and the pack `version`; ETag = `"bh-<version>"`. `If-None-Match` or `since=<current>` answers 304. A full pack is ~600 rows (≈100 KB gzipped), so deltas are not worth their complexity; `since` is kept only as a cheap "anything new?" check.

### D4. Recognition
- **Device:** `google_mlkit_image_labeling` (bundled base model, 400+ English labels). The word bank's `model_labels` is the "custom label map": a label maps to every word whose `model_labels` contains it. A result is final when the best mapped label has confidence ≥ 0.80 (`bhDeviceThreshold`, also in the pack so it can be tuned) and the word is in the bank. Labels with ≥ 0.6 confidence that map to no word are sent as `unmatched_labels` with the check.
- **Server:** `POST .../checks/server` takes the image (≤ 512 px, JPEG, ≤ 300 KB) and `candidates` (word ids). The server rebuilds the candidate list itself — the top device candidates the app sent, plus live words for the target letter and its common confusions, capped at 20 — so the model can never answer outside the bank. `VisionClassifier` is an interface; drivers: `none` (default; answers unsure → picker) and `anthropic` (Claude vision with a constrained prompt, tool-forced JSON `{word_id|null, confidence}`), selected by `BH_VISION_PROVIDER`. The spike decides the production provider.
- **Image lifetime — deviation:** the image is read into memory, sent to the classifier and dropped. It is never written to disk, a bucket or a log. This is stricter than the RFC's 24 h bucket and keeps the backend's "never store child photos" rule.
- **Face blur:** `google_mlkit_face_detection` on device; each face box (padded 20%) is pixelated + Gaussian-blurred with the `image` package before resizing to 512 px. If face detection fails, the server check is skipped (picker), never uploaded unblurred.
- **Picker:** 3 pictures: the best candidate(s) from device/server plus distractors from the target letter, shuffled; one option is always a word for the target letter so there is no dead end.
- **Rate limits:** Redis counters per child: 3/min and 30/day (Asia/Jakarta day). Over the limit → `429 {reason:"rate_limited"}`, the app goes to the picker.
- **Outcomes:** `right` (word starts with the target letter, or syllable at level 2), `other_letter` (a bank word for another letter: "Hmm, ini gelas!"), `unsafe` (word flagged unsafe: "minta Ayah atau Ibu", no star, never spelled), `failed` (nothing recognised and the picker was dismissed).

### D5. Quota and entitlements
- `GET .../bh/quota` → `{premium, free_hunts_per_day: 1, remaining, resets_at, offline_token}`.
- `POST .../bh/hunts` with `{letter?, level?, id?, offline_token?}`: free children with a counted hunt today (another `hunt_id`) get `402 {reason:"quota", resets_at}`; levels 2–3 for free children get `402 {reason:"premium"}`. The server picks the mission letter when none is given (first letter not yet `lancar`, rotated by day).
- A hunt counts when its first check is recorded (`INSERT ... ON CONFLICT DO NOTHING` into `bh_hunt_quota`). A free child recording a check on a second hunt the same day gets `402 quota` too.
- **Offline token:** HMAC-SHA256 (`JWT_SECRET`-derived key) over `child_id|YYYY-MM-DD|free`, valid until midnight Asia/Jakarta. The app keeps the latest token; offline, a free child may start one hunt if the token is for today and no hunt was started locally today. On sync the app replays `POST /hunts` with the client-generated `id` and the token, then the queued checks; the server accepts the token's day for quota.
- Premium gates enforced on the server: level 2–3 hunts; `audio.en` stripped from the pack response for free users (bilingual); `POST .../kamus/export` 402 for free users; the report returns totals only for free users.
- Lapsed subscription: nothing is deleted; gates lock again.

### D6. Mastery
`bh_letter_stats` is recomputed for the affected letter after every recorded check, and for all children with activity in the last 15 days by a nightly job (01:00 Asia/Jakarta, same ticker pattern as `main.go`). Over the last 14 days: `found` = right checks, `built` = level-3 hunts with a right check, `confusions` = `{letter: count}` of `other_letter` outcomes and reports; `lancar` if found ≥ 3, built ≥ 1 and no confusions; `belajar` if found ≥ 1; else `belum`.

### D7. App structure
- Module `lib/features/berburu_huruf/` with `data/` (API, models, pack store, kamus store, sync queue), `recognition/` (labeller, face blur, pipeline), `bloc/` (`HurufHubCubit`, `MisiBloc`, `CheckBloc`, `SusunCubit`, `KamusCubit`, `LaporanCubit`) and `ui/`.
- **Navigation — deviation:** screens are pushed on the Belajar tab's navigator from the Huruf hub (the RFC's `/belajar/huruf/...` GoRouter paths don't exist; Huruf already lives in `BelajarTab`). BhLaporan is pushed behind `ParentalGate` (the RFC's `/orangtua/huruf`).
- **Kamus storage — deviation:** a JSON file in app documents (`bh/kamus.json`) plus photos under `bh/photos/`, behind a `KamusStore` interface, instead of Drift. ≤ 600 entries per child does not justify a SQL engine and codegen.
- **Spelling playback:** a `SpellTimeline` of steps (letter name clip from the Huruf letter's audio when available, syllable clip, word clip, English clip) with fixed fallback durations, driving both highlight animation and `just_audio`.
- **Paywall:** BhPaywall is a bottom sheet with the design's benefits; "Langganan tahunan"/"Bulanan" open the existing `/premium` flow through the parental gate (prices are the store's, shown there).
- **Camera:** `camera` package, back camera, framing box; `CAMERA` permission on Android and `NSCameraUsageDescription` on iOS (already present for AR/QR — verified during implementation).

### D8. Free basic letters
`letters.is_free` and its unique index are dropped; `HurufService` no longer checks the subscription; the admin `set-free`/`unset-free` routes and the backoffice chip/toggle go. The manifest still sends `is_free: true, locked: false` so 3.0 apps keep working.

### D9. Observability
No Prometheus: the RFC metrics are derived from `bh_checks` for the backoffice (`check total by source/outcome`, device share, report rate, server checks for the cost tile) and each check logs one `slog` line (`bh_check source=… outcome=… latency_ms=…`). Alerts (report rate > 3%, device share < 70%) are shown as warning colours on Mutu pengenalan; paging is out of scope.

## Risks / Trade-offs
- ML Kit's base labels are coarse (e.g. no "guling"). → `bh_missing_labels` and the "bukan itu" reports drive the word bank; the server model covers hard objects.
- No server vision provider until the spike → `none` driver means more picker use; the picker always offers a right answer.
- Adding `camera` + two ML Kit packages grows the APK (~3–5 MB with the bundled label model). → Accepted; tracked against `apk-size-optimization`.
- Dropping `is_free` is irreversible without a migration. → Old apps keep working because the manifest fields stay.

## Migration Plan
1. Deploy backend (V76 seeds `bh_enabled = false`). 2. Content team fills the word bank. 3. Release app. 4. Turn on `bh_enabled` for the closed beta.
Rollback: turn `bh_enabled` off; tables are additive (except the dropped `is_free`).

## Open Questions
- Which server vision model wins the spike on accuracy per rupiah (the `anthropic` driver is a candidate, not the decision).
- Bundle the word pack in the binary vs download — implemented as download after the first hunt.

## Implementation notes

- Android excludes `com.google.firebase:firebase-iid` (pulled by ML Kit's unused remote-model library) and removes the camera plugin's microphone and storage permissions.
- iOS deployment target is raised to 15.5 for ML Kit. No iOS build has been run.
- Queued offline work is sent the next time Berburu Huruf talks to the server (hub open, hunt start, check, Kamus), not by a connectivity listener.
- The in-hunt paywall sheet explains the benefits and sends the parent to `/premium` for plans and purchase; it does not list prices itself.
- Screens follow the designs' content and flow with simpler visuals; "Ejaan" has no setting (spelling is always by syllable). The Mutu page's confusion rows offer only "Tinjau".
- Not run on a physical device: camera capture, ML Kit labels and face detection are covered by fakes only.
