## Context
Source documents: PRD and RFC "Tanya Alam" (Nov 17, 2026). Base branch for all three repos: `cart` (it carries the shopping cart, Belajar Angka/Huruf, configurable Belajar menu, and migrations up to V70). The RFC assumes a schema that differs from the repo:

| RFC assumption | Repo reality on `cart` |
| --- | --- |
| `/v1/...` app routes, "active child header" | unversioned routes; child-scoped data under `/children/:childId/...` (growth, huruf, angka), child ownership checked against the parent JWT |
| `parent_gate_at` on the session (server) | no server gate; `ParentalGateGuard` + `parental_gate_session.dart` on the device |
| Kartu Koleksi `organisms` | `ar_cards` (text id) |
| `owned_cards` | `user_entitlements(user_id, product_id)` via `product_ar_cards`, plus `ar_cards.is_free`; per parent account, not per child |
| `owned_cards.finder_badge_at` | new `child_card_finds(child_id, ar_card_id, found_at)` |
| Premium entitlement check | `EntitlementService.HasActiveSubscription(userID)` |
| push service | `NotificationService.SendToUser` (FCM) |
| object storage with signed upload | `storage.Store` has `Put` / `URL` only (Local and R2 via aws-sdk-go-v2 s3); presign, get and delete must be added |
| roles `nature_writer`, `nature_reviewer`, `admin` | admin roles `editor`, `publisher` (+ admin check) |
| `lib/features/tanya_alam/` | `lib/data/{api,models,repositories}`, `lib/core/<feature>`, `lib/presentation/screens/<feature>` |
| `child_badges` | repo already has `children_badges` (star badges); Tanya Alam badges go in a separate `nature_badges` table |
| template counter (implicit) | `nature_template_counts(provider, taxon_key, group_code, count, last_seen_at)` |
| PDF | `github.com/go-pdf/fpdf` already in `go.mod` (printable cards) |
| app has camera, ML Kit, sqflite, TTS | none of these packages are in `pubspec.yaml` yet |

## Goals / Non-Goals
- Goals: spoken answer within 5 s (p90, 4G); zero dangerous species shown as safe on the evaluation set; no generated text ever reaches a child; no face photo ever leaves the phone; cost ≤ €0,01 per photo; reuse auth, entitlements, push, storage, feature flags and the parental gate.
- Non-goals: PRD FUTURE items, BioCLIP self-hosting, GPS, sharing, video/live AR, mushroom edibility, pet breeds.

## Decisions

### 1. One `nature` package, one `Identify` entry point
Go package `nature/` holds `Provider`, `Candidate`, `Query`, `Answer`, the router, calibration, banding, strictest-safety and content resolution, with no Gin or GORM in its core so it is unit-testable with fixed candidate lists. `services/nature_service.go` wires DB, storage, quota and logging around it.

```go
type Provider interface {
    Name() string
    Identify(ctx context.Context, img []byte, hint Group) ([]Candidate, error)
    UnitCostEUR() float64
}
```

Adapters: `plantnet` (plants), `kindwise_insect` (insects), `kindwise_plant` (plant fallback), `vision` (animals/unknown, group + common name only, JSON output). Each takes its key and base URL from the environment; with no key the adapter reports itself unavailable and the router skips it. Tests use recorded HTTP responses.

### 2. Pipeline (RFC order, unchanged)
group hint → route from `nature_settings.routes` (primary + fallback) → 3,5 s per call, one fallback on error/timeout, 5 s total → isotonic calibration from `provider_calibrations` (identity curve until fitted) → map taxon keys (GBIF id, else scientific name) to `species`, walking up to genus/family when the species is missing → band (high: top ≥ `t_high` 0,7 and top − second ≥ 0,2; medium: top ≥ `t_low` 0,4; else low) → strictest safety (max over top, any candidate ≥ 0,15, top's look-alikes, never-safe taxon rules: Serpentes, Fungi, Vespidae, Apidae, Araneae, hairy-caterpillar flag) → log `identifications`.
Severity order: `ok < care < no_touch < poison_eat`. A never-safe match forces at least `no_touch` (or `poison_eat` for Fungi) even when the library entry says otherwise, so a mis-typed entry cannot make a snake safe.

### 3. Content only from the library or templates
`ResolveContent` returns name, facts (by age: 3–6 → `facts_young`, 7–9 → `facts_older`, falling back to the other set), safety message, first-aid note, talk prompt, audio keys and `content_source` (`curated` | `template`). For a species not in the library the provider common name is shown only if it passes a word blocklist, else the group name; facts come from `group_templates`. Pets and farm animals (kucing, anjing, ayam, kambing…) are library entries at common-name level. Only `live` species versions are served; drafts are never visible to the app. Every template answer bumps a counter per provider taxon that feeds the writing queue.
Child age comes from `children.date_of_birth` at request time.

### 4. Photo flow and storage
`POST /children/:childId/nature/uploads` returns a 10-minute presigned PUT URL for key `nature/tmp/<uuid>.jpg` (R2) or a local upload endpoint in dev (`Local` store). `storage.Store` gains `PresignPut`, `Get`, `Delete`, `Copy`. `identify` reads the object, runs the server face check, sends bytes only (no IDs) to the provider. A worker deletes `nature/tmp/*` older than 24 h and nulls `identifications.photo_key` (R2 lifecycle rule as a second line of defence). Journal photos are copied to `nature/journal/<child>/…` only if the parent turned cloud storage on.

### 5. Server-side face re-check
The RFC requires the server to repeat the face check so a modified app cannot bypass it. There is no face model in the backend today. Decision: a `FaceDetector` interface called before any provider; the first implementation asks the configured `vision` provider for a face flag in the same request style, and refuses (`band = refused`, object deleted) when a face is reported or the detector is unavailable **and** `nature_settings.require_server_face_check = true`. Default in the closed beta: on-device check required, server check on when the vision vendor is chosen. Open question below.

### 6. Quota and abuse caps
`nature_quota(child_id, day)` reserved with the conditional `UPDATE … used < $limit` (insert-on-conflict for the first photo) in the transaction that logs the identification, day in Asia/Jakarta, limit 30 with an active subscription else 3 (both from settings). Refunded if every provider fails. Retakes for blur, face or not-nature never reach the server, so never count. Redis sliding window: 60/day per account and per `X-Device-Id` → 429. The app does not send a device id today, so it adds `X-Device-Id` (random UUID kept in secure storage) to Tanya Alam calls. Pl@ntNet free tier: adapter counts calls per UTC day and routes plants to the fallback above 450.

### 7. Journal and rewards in one transaction
`POST /children/:childId/nature/journal` is idempotent on a client UUID; upserts `(child_id, species_id)`, recomputes level (thresholds 1/10/20/30/50 from settings), awards group badges once, advances this week's missions (rule JSON `{group, colour_tag, trait, count}`), and checks Kartu Koleksi: `species.ar_card_id` → owned (entitlement or free) → insert `child_card_finds` if missing and return the related Discovery; not owned → return the card / box name only, no price, no buy button. Response `{entry, level_up, new_badges[], mission_updates[], card_match}`. Mission claim is a separate call returning the sticker.

### 8. Parent view and notifications
Parent endpoints are under the same child routes and require the parent JWT that owns the child. The app reaches them only through `ParentalGateGuard` (existing 10-minute rule). Summary returns week counts, danger events (`no_touch`, `poison_eat`), entries with talk prompt and facts heard, refused captures without images. "Minutes outside" = sum of camera sessions capped at 10 min each, sent by the app with each identify, labelled as Tanya Alam time.
Danger push: on a `no_touch`/`poison_eat` result, enqueue `SendToUser` type `nature_danger`, at most one per child per 10 min, off when the parent setting is off. Weekly push: cron Sunday 16:00 WIB, type `nature_weekly`, only to accounts with ≥ 1 entry that week. PDF export with `fpdf`, photos only if cloud storage is on.

### 8b. Consent
First use needs parental consent inside the gate, explaining what is sent and to whom. It extends the existing `user_consents` table (V60) rather than adding a table: the migration widens the `document` CHECK to include `NATURE_PHOTOS`. Upload and identify answer 403 `CONSENT_REQUIRED` until the current version is accepted.

### 9. Deletion and retention
Delete one find soft-deletes the entry (stickers and level recompute). Delete-all enqueues a job that removes journal rows, identifications, missions/badges progress, quota rows and stored photos for the child within 24 h, logged in the admin audit log. `identifications.candidates` reduced to the chosen species after 90 days (daily worker). Account deletion (`account_deletion_service.go`) is extended to cascade the new tables.

### 10. Backoffice
Species status `draft → in_review → live`; each save creates a `species_versions` row; only a `publisher` can approve (sets `reviewed_by/at`, `current_version_id`, `status = live`); every change is written to the existing admin audit log. Audio clips (name, safety, each fact) are uploaded through the existing asset upload path. Writing queue = template counter sorted `never_safe` first, then count; "Kurasi" claims a row. Quality page reads `identifications` aggregates. Evaluation: upload a CSV + images zip of labelled photos, run against selected providers in a background job, store metrics (correct at species / common name, band mix, calibration error, **dangerous missed**) and compare with the last run; calibration curves can be fitted from a run and saved to `provider_calibrations`.

### 11. App architecture
- `TanyaAlamFlag` from `app_feature_flags` key `tanya_alam` (fail-closed) **and** `GET …/nature/config.enabled` (kill switch).
- Capture: `camera` package, full-screen preview with framing guide, 72 px shutter, spoken hint. After capture, in an isolate: blur (variance of Laplacian on a 256 px copy) and darkness (mean < 40), then ML Kit face detection (any face ≥ 4 % of the image → delete file, write a refused record, spoken message), then ML Kit image labeling for "is it nature" + group hint. Thresholds come from config. Then resize to 1024 px long side, JPEG 80, EXIF stripped (`image` package re-encode).
- `CaptureCubit`: aim → checking → uploading → identifying → result | pick | retake | refused | queued (offline). Progress screen after 1 s.
- Offline: `sqflite` stores queued photos and journal entries (client UUID); `UploadQueue` drains on connectivity. Journal reads come from sqflite first, then sync.
- Result screen: photo, name, group tag, play button, one fact at a time, safety badge, source line ("Penjelasan ditulis dan diperiksa tim arunika" / "Penjelasan singkat otomatis"), "Simpan ke Jurnal", "Bukan ini?". Danger: full-width banner before the name, read first; "Panggil Ayah atau Ibu" plays a loud bundled call sound; adult first-aid card below. No percentages shown.
- Audio: `just_audio` with prefetch of name and safety clips. Template answers have no recorded audio; decision: use on-device `flutter_tts` (id-ID) for them in this change, because a server TTS vendor is not chosen; if the device has no Indonesian voice, the text is shown and the play button is hidden. Open question below.
- Routes: `/tanya-alam` (Jurnal Alam), `/tanya-alam/kamera`, `/tanya-alam/hasil/:id`, `/tanya-alam/ortu` (wrapped in `ParentalGateGuard`), `/tanya-alam/ortu/pengaturan`, consent sheet on first use inside the gate.
- Entry points: Belajar hub card (same style as Angka/Huruf, driven by the configurable Belajar menu if the menu key exists, else a static card behind the flag), Beranda featured card under the banner, latest find in "Lanjutkan belajar", "Jurnal Alam hamiz" parent card, Profil → child → Jurnal Alam.
- Theme: tint `#E6F2D8`, ink `#3F7A1F`; everything else from the app theme.

## Risks / Trade-offs
- **Dangerous animal shown as safe** → strictest-candidate rule, never-safe taxon rules enforced in code (not only data), zero-miss gate on the evaluation set, reviewer sign-off, unit tests per never-safe group.
- **APK size** (ML Kit face + labeling, camera) → use the bundled-model-free variants where available (Play services dynamic download on Android), measure against the `apk-size-optimization` budget in CI.
- **Providers not contracted yet** → adapters are inert without keys; closed beta uses the Pl@ntNet free tier; the `vision` vendor is open.
- **Server face check depends on the vision vendor** → setting `require_server_face_check`, off only for internal testing.
- **Template TTS quality on devices without id-ID voice** → text-only fallback; server TTS later.
- **Large change across three repos** → built in the RFC order: backend (data, pipeline, API) → backoffice (library, review) → app; each repo gets its own PR on `feat/tanya-alam` against `cart`; content and evaluation set can be prepared in parallel once the backoffice exists.

## Migration Plan
1. `V71__create_tanya_alam.sql`: enums, tables, indexes, `user_consents.document` CHECK widened with `NATURE_PHOTOS`, `tanya_alam` flag (off), default `nature_settings` (routes, thresholds 0,7/0,4, limits 3/30/60, levels, badges, `cost_alert_eur`, `enabled = true`, `require_server_face_check = false`), and `group_templates` seed for every group with the strictest safety for never-safe groups.
2. Deploy backend; staff write the first 100 species (danger groups first) and the evaluation set in the backoffice.
3. Run the evaluation; fit calibration; confirm dangerous-missed = 0.
4. Release the app with the flag off → staff → closed beta 200 families (Pl@ntNet free tier) → all, with the Beranda featured card for 4 weeks.
Rollback: flag off hides every entry point; `nature_settings.enabled = false` shows "Tanya Alam sedang istirahat"; tables are additive.

## Open Questions
- Which general vision model for animals / unknown (and server face flag), and its data terms for children's photos (no training, no retention).
- Do Pl@ntNet Pro terms allow an app with subscriptions? Kindwise data terms for children's photos.
- Template-answer voice: on-device TTS (this change) vs a server TTS vendor with the narrator's voice.
- Who is the reviewer, and the fee per species entry.
- Lawyer review of the consent text and the "answers can be wrong" terms wording.
