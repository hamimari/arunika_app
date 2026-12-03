Branch `feat/tanya-alam` in each repo, based on `cart` (after `update-backoffice-roles` merges); one PR per repo against `cart`. Order: backend → backoffice → app. Parent view is the separate change `add-tanya-alam-parent-view`.

## 0. Decisions and external steps (block launch, not code)
- [x] 0.1 Animals and insects: self-hosted BioCLIP 2 at launch; paid specialists later
- [x] 0.1a Product model: part of the existing monthly Akses Premium; no new product, price, package type or table
- [x] 0.1b VPS is 2 vCPU / 8 GB: `nature-clip` runs ONNX int8, capped at 2 GB and 1.5 CPUs, one photo at a time; BioCLIP v1 as fallback
- [x] 0.1c Tanya Alam terms text, version 2026-12-01, adopted: `terms-tanya-alam-2026-12-01.md` (entity "Arunika", server in Indonesia, temp photos in Cloudflare R2). No legal review (owner decision); emergency numbers stay in the terms only
- [x] 0.2 Pl@ntNet licence checked: commercial use free up to 500/day; Pro €1.000/yr incl. 200k then €5/1.000; photos not stored
- [ ] 0.3 Pl@ntNet account (one per legal entity) and API key in the deploy secret store; Pro contract before 450/day
- [ ] 0.4 Assign approvers and reviewers in the backoffice (after `update-backoffice-roles`)

## 1. Backend: legacy badges out, new badges in (arunika-backend)
- [x] 1.1 Remove `models/badge.go`, `models/children_badges.go`, `services/badge_service.go` (+ test), `handlers/badge_handler.go`, `GET /badges`, `/admin/content/badges` routes and service methods, award calls in `tracing_service.go` / `counting_service.go`, `UserBadge` in account deletion, registry wiring
- [x] 1.2 New `badges` + `child_badges` models, `BadgeService.Evaluate` with rule types `nature_group_count`, `nature_card_finds`; unit tests

## 2. Backend data
- [x] 2.1 `V72__tanya_alam_and_badges.sql`: drop `user_badges`, `badges`; new badge tables + seed; Tanya Alam enums and tables; `tanya_alam` flag (off); default `nature_settings`; group templates seed
- [x] 2.4 Widen `user_consents.document` with `TANYA_ALAM`; Tanya Alam terms version
- [x] 2.5 Access check for Tanya Alam = `HasActiveSubscription`; tests that a lapsed or free account gets 402 and a subscriber without consent gets 403
- [x] 2.2 `models/nature.go`; account deletion covers the new tables
- [x] 2.3 `storage.Store`: `PresignPut`, `Get`, `Delete`, `Copy` for Local and R2, with tests

## 3. Backend recognition (`nature/` package)
- [x] 3.1 `Provider` interface; `plantnet` adapter (v2 identify, GBIF id mapping, free-tier counter, credit); recorded-response tests incl. timeout and error
- [x] 3.2 Router with per-group optional primary / fallback, 3,5 s per call, 5 s budget, template-only groups
- [x] 3.3 Calibration and banding
- [x] 3.4 Library mapping (GBIF key, scientific name, walk up to genus / family; pets at common-name level)
- [x] 3.5 Strictest safety incl. never-safe taxon rules and never-safe hint labels; unit tests per never-safe group and the bee / hover fly case
- [x] 3.6 Content resolution (age fact set, curated vs template, audio URLs, blocklist, template counter); test that no provider text passes through
- [x] 3.7 `FaceDetector` interface + `require_server_face_check` (off)
- [x] 3.8 `nature-clip` Python service (FastAPI, onnxruntime, BioCLIP 2 int8 / BioCLIP v1): export script, `/classify`, `/labels`, health; Dockerfile; docker-compose with `mem_limit: 2g`, `cpus: 1.5`; VPS deploy; pinned model revision
- [x] 3.9 Go `bioclip` adapter; label-set rebuild when species go live / down; group prompts; recorded-response tests
- [x] 3.10 Stale-clip tracking for audio URLs: a stale clip is never played, and the backoffice lists every unplayable clip under Mutu dan biaya

## 4. Backend app API
- [x] 4.1 Routes under `/children/:childId/nature/*` with child-ownership check; `402 PURCHASE_REQUIRED` without an active Akses Premium subscription; `403 CONSENT_REQUIRED` without current `TANYA_ALAM` consent; `POST /nature/consent` called from the terms sheet on first open
- [x] 4.2 `GET config`, `POST uploads`, `POST identify` (quota reserve / refund, Redis caps per account and `X-Device-Id`, log), `pick`, `wrong`, refused-capture report
- [x] 4.3 `POST journal` (idempotent; level, badges, missions, Kartu Koleksi match in one transaction), `GET journal`, `POST missions/:id/claim`
- [x] 4.4 Workers: temp-photo purge (24 h), candidate reduction (90 days), daily cost alert
- [x] 4.5 Quota race test; API tests against Postgres with fake providers and fake storage
- [x] 4.6 `openapi.yaml` and contract tests

## 5. Backend backoffice API
- [x] 5.1 Species list, get, put (new version, audio URL HEAD check), submit (reviewer), approve (approver / admin, refused with stale or missing clips), audit log
- [x] 5.2 Look-alikes, AR card link, group templates (text + audio URLs)
- [x] 5.3 Writing queue and "Kurasi"
- [x] 5.4 Quality and cost aggregates
- [x] 5.5 Settings (routes, thresholds, limits, prices, Pl@ntNet plan, cost alert, missions, kill switch)
- [x] 5.6 Badges CRUD (reviewer edits, approver activates)
- [x] 5.7 Evaluation runs with dangerous-missed metric and calibration fit
- [x] 5.8 Tests and `openapi.yaml`

## 6. Backoffice (arunika-backoffice)
- [x] 6.1 Remove the old `BadgesPage.tsx` and its API calls; new Lencana page
- [x] 6.2 "Tanya Alam" nav and routes
- [x] 6.3 Pustaka spesies
- [x] 6.4 Edit spesies (fields, 90-char counter, audio URL fields with play per clip and stale markers, look-alikes, AR card picker, live app preview, submit / approve by role)
- [x] 6.5 Templat grup, Antrean tulis, Mutu dan biaya, Pengaturan, Evaluasi
- [x] 6.6 Vitest per page; contract fixture synced; `make test-all`

## 7. App (arunika_app)
- [x] 7.1 Dependencies (`camera`, `google_mlkit_face_detection`, `google_mlkit_image_labeling`, `image`, `sqflite`), camera permission strings, APK size check
- [x] 7.2 `NatureApi`, models, `NatureRepository`, `X-Device-Id`, `tanya_alam` flag
- [x] 7.3 On-device checks in an isolate (face, blur / light, nature labels + hint labels, image prep); tests on a fixed image set
- [x] 7.4 `JournalStore` (sqflite) with offline sync: a find is written to the device before it is sent, and a retry reuses its client id
- [x] 7.5 `CaptureCubit` and camera screen
- [x] 7.6 Result, pick, retake and refused screens; "Bukan ini?"; Pl@ntNet credit
- [x] 7.7 Danger banner read first, warning played alone before the name, first-aid card; audio from URLs, no play button at all on a missing or stale clip (prefetch dropped: one player cannot hold a second recording ready, and another player's fetch is not reused)
- [x] 7.8 Jurnal Alam, stickers, filters, hint stickers, level, badges, missions, celebrations, "sungguhan!" (no buy button)
- [x] 7.9 Locked preview for non-subscribers ("Minta Ayah atau Ibu"), parental gate then the existing Akses Premium screen; first-open terms screen with checkbox for subscribers (then `POST /nature/consent`); re-accept screen when the terms version changes
- [x] 7.10 Entry points: Belajar hub card, Beranda featured card, "Lanjutkan belajar" item; routes
- [x] 7.11 Widget and cubit tests written; CI runs analyze + tests (Flutter's packages cannot be fetched in the build sandbox, so they have not been run here)

## 8. Content, evaluation and rollout
- [ ] 8.1 Evaluation set (500 photos, ≥ 60 never-safe); measure RAM, p90 latency on the 2 vCPU / 8 GB VPS and accuracy per group for BioCLIP 2 int8 and BioCLIP v1; pick one; fit calibration; dangerous missed = 0
- [ ] 8.2 First 100 species with audio URLs approved, danger groups first; group templates with audio
- [ ] 8.3 `add-tanya-alam-parent-view` shipped before the family beta
- [ ] 8.4 Flag off → staff → closed beta 200 families → all
- [x] 8.5 `STATUS.md` in each repo branch
- [x] 8.6 `openspec validate add-tanya-alam --strict`
