Branch `feat/tanya-alam` in each repo, based on `cart`; one PR per repo against `cart`. Order: backend → backoffice → app.

## 0. Decisions and external checks (do not block the code; block launch)
- [ ] 0.1 Choose the general vision model for animals / unknown and the server face flag; confirm its data terms (no training, no retention on children's photos)
- [ ] 0.2 Confirm Pl@ntNet Pro terms for a subscription app, and Kindwise data terms
- [ ] 0.3 Template-answer voice: on-device `flutter_tts` (this change) or server TTS later
- [ ] 0.4 Name the reviewer and the fee per species entry
- [ ] 0.5 Lawyer review of consent text and terms wording ("arunika yakin" is not a guarantee)
- [ ] 0.6 Provider API keys in the deploy secret store

## 1. Backend data (arunika-backend)
- [ ] 1.1 `V71__create_tanya_alam.sql`: `safety_level` and `answer_band` enums; `species`, `species_versions`, `species_lookalikes`, `group_templates`, `identifications`, `journal_entries` (+ `client_id` unique), `missions`, `child_missions`, `nature_badges`, `nature_quota`, `refused_captures`, `provider_calibrations`, `nature_settings`, `child_card_finds`, `nature_template_counts`; widen `user_consents.document` with `NATURE_PHOTOS`; `tanya_alam` flag (off); default settings; group template seed with strictest safety for never-safe groups
- [ ] 1.2 `models/nature.go`; account deletion cascades the new tables
- [ ] 1.3 `storage.Store`: `PresignPut`, `Get`, `Delete`, `Copy` for Local and R2, with tests

## 2. Backend recognition (`nature/` package)
- [ ] 2.1 `Provider` interface, `Candidate`, `Query`, `Answer`; adapters `plantnet`, `kindwise_insect`, `kindwise_plant`, `vision` (inert without keys); recorded-response tests incl. timeout and error
- [ ] 2.2 Router with 3,5 s per call, one fallback, 5 s total budget; Pl@ntNet daily counter (> 450 → fallback)
- [ ] 2.3 Calibration (isotonic curve, identity default) and banding
- [ ] 2.4 Library mapping (GBIF key, scientific name, walk up to genus / family; pets at common-name level)
- [ ] 2.5 Strictest safety incl. never-safe taxon rules in code; unit tests per never-safe group and the bee / hover fly case
- [ ] 2.6 Content resolution (age fact set, curated vs template, blocklist, template counter); test that no provider text is passed through
- [ ] 2.7 `FaceDetector` interface + `require_server_face_check` setting

## 3. Backend app API
- [ ] 3.1 Routes under `/children/:childId/nature/*` with child-ownership check; consent check
- [ ] 3.2 `GET config`, `POST uploads`, `POST identify` (quota reserve / refund, Redis caps per account and `X-Device-Id`, log, danger push), `pick`, `wrong`
- [ ] 3.3 `POST journal` (idempotent; level, badges, missions, Kartu Koleksi match in one transaction), `GET journal`, `POST missions/:id/claim`
- [ ] 3.4 Parent: `GET summary`, `DELETE journal/:id`, `DELETE data` (async job, audit log), `GET export.pdf` (fpdf), parent settings get / put
- [ ] 3.5 Workers: temp-photo purge (24 h), candidate reduction (90 days), delete-all job, daily cost alert, weekly Sunday 16:00 WIB push
- [ ] 3.6 Quota race test (10 parallel at `limit − 1` → exactly one); API tests against Postgres with fake providers and fake storage
- [ ] 3.7 `openapi.yaml` and contract tests

## 4. Backend backoffice API
- [ ] 4.1 `/bo/...` species list, get, put (new version), submit, approve (publisher only), audit log
- [ ] 4.2 Look-alikes, AR card link, audio upload through the existing asset path
- [ ] 4.3 Writing queue (never-safe first, then count) and "Kurasi" claim
- [ ] 4.4 Quality and cost aggregates
- [ ] 4.5 Settings get / put (routes, thresholds, limits, prices, cost alert, missions, kill switch)
- [ ] 4.6 Evaluation runs: upload labelled set, background run, metrics incl. dangerous missed, compare with last run, save fitted calibration
- [ ] 4.7 Tests and `openapi.yaml`

## 5. Backoffice (arunika-backoffice)
- [ ] 5.1 "Tanya Alam" nav and routes
- [ ] 5.2 Pustaka spesies (list, filters)
- [ ] 5.3 Edit spesies (all fields, 90-char fact counter, audio upload, look-alikes, AR card picker, live app preview, template text seen so far, submit / approve by role)
- [ ] 5.4 Antrean tulis with "Kurasi"
- [ ] 5.5 Mutu dan biaya
- [ ] 5.6 Pengaturan and Evaluasi
- [ ] 5.7 Vitest for each page; contract fixture synced; `make test-all`

## 6. App (arunika_app)
- [ ] 6.1 Dependencies (`camera`, `google_mlkit_face_detection`, `google_mlkit_image_labeling`, `image`, `sqflite`, `flutter_tts`), camera permission strings (Android / iOS), APK size check against the budget
- [ ] 6.2 `NatureApi`, models, `NatureRepository`, `X-Device-Id` header, `tanya_alam` flag in `FeatureFlagsNotifier`
- [ ] 6.3 On-device checks (`face_check`, `quality_check`, `nature_labeler`, `image_prep`) in an isolate, thresholds from config; unit tests on a fixed image set
- [ ] 6.4 `UploadQueue` and `JournalStore` (sqflite) with offline sync
- [ ] 6.5 `CaptureCubit` and camera screen (framing guide, spoken hint, 72 px shutter, remaining count, gallery when allowed)
- [ ] 6.6 Result, pick (look-alikes), retake and refused screens; progress after 1 s; "Bukan ini?"
- [ ] 6.7 Danger banner read first, "Panggil Ayah atau Ibu" sound, first-aid card; audio prefetch with `just_audio`; template answers via TTS with text fallback
- [ ] 6.8 Jurnal Alam home, stickers, filters, hint stickers, level, badges, missions, celebrations in API order, "sungguhan!" card match (no buy button)
- [ ] 6.9 Parent journal, settings, consent sheet and limit-reached Premium offer, all behind `ParentalGateGuard`; delete one / all; PDF export share
- [ ] 6.10 Entry points: Belajar hub card, Beranda featured card, "Lanjutkan belajar" item, Jurnal Alam parent card, Profil → child → Jurnal Alam; routes in `app_router.dart`
- [ ] 6.11 Widget and cubit tests (capture states, bands, danger order, offline queue, limit without offer for the child, flag off hides entry points); CI runs analyze + tests (no Flutter in this environment)

## 7. Content, evaluation and rollout
- [ ] 7.1 500-photo evaluation set (≥ 60 never-safe); run providers; fit calibration; dangerous missed = 0
- [ ] 7.2 First 100 species written and approved, danger groups first; group templates reviewed
- [ ] 7.3 Release with the flag off → staff → closed beta 200 families (Pl@ntNet free tier) → all, Beranda featured card for 4 weeks
- [ ] 7.4 Update `STATUS.md` in each repo branch (done / left / blockers)
- [ ] 7.5 `openspec validate add-tanya-alam --strict`
