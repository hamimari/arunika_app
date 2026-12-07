# Tasks — add-peta-petualangan

Read first: `proposal.md`, `design.md` (mismatches M1–M20, decisions D-*, SECURITY S1–S20, gaps G1–G28), `api-contract.md` (routes, fields, codes, limits), `test-matrix.md` (test names). Do not start before the proposal is approved.

Repos (branch `feat/peta-petualangan`, based on `feat/momen-tumbuh`): backend `../arunika-backend_pp`, backoffice `../arunika-backoffice_pp`, app = this worktree (`arunika_app_pp`, package `arunika_app`). Never edit an applied migration. Responses `{"data": …}`; errors `{"error","code"}`. Never log what design.md D-LOG lists. UI strings Indonesian; never a bare "salah" to a child.

The three work packages can run in parallel against `api-contract.md`. Merge order: Backend → Backoffice → App. Shared fixtures are created in B2 (backend is the canonical copy) and copied byte for byte into the app in A3.1.

## 0. Human prerequisites (not code; record outcomes in the PR description)
- [ ] 0.1 Rendering spike on a physical 2 GB Android phone (G5): throwaway branch, 300 placeholder items on both layers, tilt view, `flutter run --profile`; record fps. ≥ 55 fps → keep the CustomPainter design; else enable the raster fallback of A5.2.
- [ ] 0.2 Artwork (G4): 32 component SVGs + 3 base SVGs following the style guide, uploaded in the backoffice once WP-O ships.
- [ ] 0.3 Riddle library (G2): ≥ 3 riddles per component that can hide a clue, recorded voices (ADTS AAC or MP3 ≤ 10 s, ≤ 300 KB), entered in the backoffice.
- [ ] 0.4 Rude-word list (G16) for `clue_filter_words.json`; when it changes, update the file in both repos and both pinned hashes.
- [ ] 0.5 Lawyer review of the sharing consent text in `lib/features/peta_petualangan/ui/pp_strings.dart` (G6) before `pp_sharing` goes on in production.
- [ ] 0.6 Ops: private R2 bucket (no public access) and env vars (G17) in staging and production.
- [ ] 0.7 Moderator staffing for the hold queue before `pp_sharing` goes on (G1).

## WP-B. Backend (`arunika-backend_pp`)

### B0. Preparation
- [ ] B0.1 Confirm V79 is free: `ls db/migrations | sort -V | tail -3` and `git log --all --format='' --name-only -- db/migrations | grep -oE 'V[0-9]+__' | sort -uV | tail -3`. If taken, use the next number and update every reference in this change.

### B1. Migration and seeds
- [ ] B1.1 Create `db/migrations/V79__create_peta_petualangan.sql` with exactly the DDL in design.md D-DATA.
- [ ] B1.2 Append seeds to the same file:
  - `pp_components` (id, name, grp, app_tab, layer, w, h, flags; `sort` = list position × 10; `svg_key` NULL): `kupu` Kupu-kupu hiasan stiker keduanya 1×1 rotatable · `bunga` Bunga hiasan stiker keduanya 1×1 · `batu` Batu hiasan stiker keduanya 1×1 · `pohon` Pohon alam gambar luar 1×1 · `cemara` Cemara alam gambar luar 1×1 · `semak` Semak alam gambar luar 1×1 · `kolam` Kolam alam gambar luar 2×1 **unsafe** · `rumah` Rumah bangunan gambar luar 2×2 links_layer · `sekolah` Sekolah bangunan gambar luar 2×2 links_layer · `pagar` Pagar bangunan jalur luar 1×1 is_path connects rotatable · `kotak_surat` Kotak surat bangunan gambar luar 1×1 · `ayunan` Ayunan bermain gambar luar 1×1 rotatable · `perosotan` Perosotan bermain gambar luar 1×1 rotatable · `bangku` Bangku bermain gambar luar 1×1 rotatable · `jalan_setapak` Jalan setapak jalur jalur luar 1×1 is_path connects · `jalan_raya` Jalan raya jalur jalur luar 1×1 is_path connects **unsafe** · `kasur` Kasur perabot perabot dalam 1×2 rotatable · `sofa` Sofa perabot perabot dalam 2×1 rotatable · `lemari` Lemari perabot perabot dalam 2×1 rotatable **blocking** · `tv` Meja TV perabot perabot dalam 2×1 rotatable · `meja_makan` Meja makan perabot perabot dalam 2×2 rotatable · `meja_belajar` Meja belajar perabot perabot dalam 2×1 rotatable · `rak_buku` Rak buku perabot perabot dalam 2×1 rotatable · `karpet` Karpet mainan mainan dalam 3×2 rotatable · `kotak_mainan` Kotak mainan mainan mainan dalam 1×1 · `pot_tanaman` Tanaman mainan mainan dalam 1×1 · `kompor` Kompor ruang ruangan dalam 1×1 rotatable **unsafe** · `bak_mandi` Bak mandi ruang ruangan dalam 2×1 rotatable **unsafe** · `tangga` Tangga ruang ruangan dalam 1×2 rotatable **unsafe** · `kulkas` Kulkas ruang ruangan dalam 1×1 **blocking** · `bendera` Bendera penanda penanda keduanya 1×1 · `peti` Peti harta penanda penanda keduanya 1×1. (32 rows.)
  - `pp_bases`: `halaman_v2` (outside), `denah_2kamar_v1` (inside), `denah_sekolah_v1` (inside).
  - `pp_templates` (`status 'live'`, every item `"by":"parent"`, each doc must pass B2.2):
    - `rumah_halaman` "Rumah + halaman", {dalam,luar}, free. Grid 14×18. `luar` base `halaman_v2`: items `rumah` (3,4) `links:"door_front"`, `kolam` (10,3), `perosotan` (9,12), `bunga` (6,7); paths `jalan_setapak` [[4,6],[5,11],[7,16]], `jalan_raya` [[0,17],[13,17]]. `dalam` base `denah_2kamar_v1`: rooms r1 "Kamar" kamar [0,0,6,7], r2 "Kamar mandi" kamar_mandi [6,0,4,4], r3 "Dapur" dapur [10,0,4,7], r4 "Ruang keluarga" ruang_keluarga [0,7,14,11]; items `kasur` (1,1) room r1, `bak_mandi` (7,1) r2, `kompor` (11,1) r3, `sofa` (3,10) r4. Door `door_front` a {dalam,7,16} b {luar,4,6}.
    - `dalam_rumah` "Dalam rumah saja", {dalam}, free: rooms Kamar 1 [0,0,7,7] kamar, Kamar 2 [7,0,7,7] kamar, Kamar mandi [0,7,4,4] kamar_mandi, Dapur [10,7,4,5] dapur, Ruang keluarga [0,11,14,7] ruang_keluarga; items kasur ×2, sofa, kompor; no doors.
    - `halaman` "Halaman atau taman", {luar}, free: path `jalan_setapak`, items pohon, bangku, bunga, ayunan.
    - `sekolah` "Sekolah", {dalam,luar}, **premium**: rooms Kelas kelas, Perpustakaan perpustakaan, Toilet toilet, Kantin kantin; `luar` item `sekolah` with `links:"door_front"`, ayunan, perosotan; one door `door_front`.
  - `pp_riddles` (`status 'draft'`, no voice, ages 3–6 unless noted): kasur ×3 and sofa ×3 (texts of design p02 options 1 and 2), perosotan: "Naik pelan-pelan, lalu meluncur. Cari di ujung bawahku!", "Aku licin dan berwarna kuning. Lihat di dekat tempat naikku!", "Cari aku: wuuush, anak-anak meluncur di aku!"; bunga: "Cari bunga warna-warni di dekat rumah!", "Harta ada di antara bunga!", "Bunga menyimpan rahasia. Lihat di baliknya!"; tv (4–8): "Aku memegang televisi. Cari di laci paling bawah!"; pot_tanaman: "Aku punya daun dan bunga, dan aku suka disiram. Lihat di belakangku!". Every text must pass the clue filter (B2.4).
  - `pp_hunt_ideas` (`status 'live'`): "Dari kamar ke halaman" [kasur/dalam, sofa/dalam, perosotan/luar, bunga/luar] free; "Petualangan kamar" [kasur/dalam, rak_buku/dalam, kotak_mainan/dalam] free; "Ulang tahun" [kasur, sofa, rak_buku, kotak_mainan, meja_makan, peti — all dalam] **premium**.
- [ ] B1.3 Test `tests/db/pp_migration_test.go`: tables exist; 32 components with the 5 unsafe and 2 blocking ids; riddle live-without-voice CHECK rejects; `pp_clues (hunt_id, position)` unique; `pp_shares.code_hash` unique partial index; both flags off.

### B2. Domain package `petualangan/` (pure Go, no DB)
- [ ] B2.1 `petualangan/doc.go`: types `MapDoc`, `Layer`, `Item`, `Path`, `Label`, `Room`, `Stroke`, `Door`, `Grid`, `PackRef`; `ParseDoc(raw []byte, mapID uuid.UUID) (*MapDoc, error)`: size ≤ 65,536, depth ≤ 8 (token stream first), `DisallowUnknownFields`, structural rules of design.md D-DOC.
- [ ] B2.2 `petualangan/docvalidate.go`: `ValidateDoc(doc *MapDoc, pack PackMeta) []DocProblem{Path, Code}` (D-DOC codes, ≤ 50, ordered by path). `PackMeta` = component id → `{Layer, W, H, IsPath, Unsafe, Blocking, Rotatable, LinksLayer}`, built from a manifest or from `pp_components` rows.
- [ ] B2.3 `petualangan/raster.go`: `Footprint`, `PathCells` (D-DOC line algorithm), `Chebyshev`.
- [ ] B2.4 `petualangan/filter.go` + `petualangan/clue_filter_words.json` (`go:embed`): `Filter(s string) []string` per D-FILTER.
- [ ] B2.5 `petualangan/validate.go`: `Validate(doc, hunt HuntInput, pack PackMeta, limits Limits, mode Mode) Result` per D-VAL (R1–R12, W1–W2, N1–N3), deterministic order.
- [ ] B2.6 `petualangan/svgcheck.go`: `CheckSVG(data []byte, maxBytes int) error` returning `*SVGError{Reason}` per D-PACK.
- [ ] B2.7 `petualangan/adts.go`: `InspectADTS(data []byte, maxMs int) (ms int, err error)`; move the ADTS frame parsing out of `services/asset_inspect.go` and call it from there (existing asset tests stay green).
- [ ] B2.8 `petualangan/sanitize.go`: `BuildSnapshot(in SnapshotInput, newID func() uuid.UUID) (Snapshot, []HoldCandidate)` per D-SHARE.
- [ ] B2.9 Fixtures in `petualangan/testdata/`: `validator_fixtures.json` (60 cases; categories in test-matrix.md §2), `clue_filter_fixtures.json` (≥ 80), `doc_fixtures.json` (≥ 30), `svg_fixtures.json` (≥ 25), `merge_fixtures.json` (≥ 20; used by Dart, canonical copy here). Case format in test-matrix.md §2.
- [ ] B2.10 Tests: `petualangan/validate_test.go`, `filter_test.go`, `doc_test.go`, `svgcheck_test.go`, `adts_test.go` (8 s ADTS ok; 31 s; MP4; MP3; ID3 prefix; truncated frame), `sanitize_test.go`, `raster_test.go` (8 octants, single point), `fixtures_pin_test.go` with `var ppFixtureSHA256 = map[string]string{…}` for every shared file (the app holds the same map).
- [ ] B2.11 `scripts/pp-fixture-hashes.sh`: prints SHA-256 of every shared file (to update both pin maps).

### B3. Private storage
- [ ] B3.1 `storage/private.go`: `PrivateStore` interface (`Put`, `Get`, `Delete`); `LocalPrivate{Dir}` (outside the public media dir; rejects keys containing `..`, a leading `/` or `\`) and `R2Private` (`CacheControl: private, no-store`). `PrivateConfigFromEnv()` reads `MEDIA_PRIVATE_DRIVER`, `MEDIA_PRIVATE_LOCAL_DIR` (default `~/.arunika/private`), `MEDIA_PRIVATE_S3_BUCKET`, `MEDIA_PRIVATE_S3_ENDPOINT`, `MEDIA_PRIVATE_S3_ACCESS_KEY_ID`, `MEDIA_PRIVATE_S3_SECRET_ACCESS_KEY` (default to the public `MEDIA_S3_*`). `Validate`: production needs `r2` and a bucket different from `MEDIA_S3_BUCKET`. Document the vars in `README.md` env table and `docker-compose*.yml` where `MEDIA_*` appear.
- [ ] B3.2 Tests `storage/private_test.go`: put/get/delete, traversal keys rejected, config matrix.

### B4. Middlewares
- [ ] B4.1 `middlewares/parent_gate.go`: `RequireParentGate(parse func(raw string) (*services.GateClaims, error))`; compares `uid` and `sid` with the JWT context; 403 `PARENT_GATE_REQUIRED`.
- [ ] B4.2 `middlewares/user_rate_limit.go`: `UserRateLimit(rdb, prefix, limit, window, failClosed)`; key `ratelimit:{prefix}:{userID}`; 429 `RATE_LIMITED` + `Retry-After`; Redis error → 503 `LIMITER_UNAVAILABLE` when failClosed, else pass.
- [ ] B4.3 `middlewares/feature_flag.go`: `RequireFlag(flags *services.FeatureFlagService, key string)` with a 30 s cache; 403 `FEATURE_DISABLED` `{"flag": key}`.
- [ ] B4.4 `middlewares/admin_feature_role.go`: `RequireAdminFeatureRole(db, roles ...string)` per D-ROLES.
- [ ] B4.5 Tests beside each file: allowed, denied, Redis down (open and closed), cache expiry, demotion effective immediately.

### B5. Parent gate
- [ ] B5.1 `services/parent_gate_service.go`: `NewChallenge(ctx, userID, sid)`, `Verify(ctx, userID, sid, challengeID, answer)`, `ParseGateToken(raw)`; purpose `parent_gate` through `signPurposeToken`/`parsePurposeToken` (add an `SID` claim field without changing existing purposes); Redis keys and limits per D-GATE; errors `ErrGateWrong{AttemptsLeft}`, `ErrGateExpired`, `ErrGateLocked{RetryAfter}`, `ErrGateUnavailable`.
- [ ] B5.2 `handlers/parent_gate_handler.go`: `POST /parent-gate/challenge`, `POST /parent-gate/verify`.
- [ ] B5.3 Tests `services/parent_gate_service_test.go`: correct answer; 3 wrong kill a challenge; lock after 10; other user/sid; expired challenge; token expiry (clock injected); Redis down → unavailable.

### B6. Models
- [ ] B6.1 `models/pp.go`: GORM structs for every V79 table with `TableName()`; JSONB via `models.JSONB`, arrays via `models.TextArray`; status constants; `models/feature_flag.go` gets `FeatureFlagPetaPetualangan`, `FeatureFlagPpSharing`.

### B7. Library reads (app)
- [ ] B7.1 `services/pp_library_service.go`: `LatestPack`, `PackMeta` (latest manifest, else `pp_components`; cached until the next publish), `Templates(userID)`, `Ideas(userID)`, `Riddles(componentID, age)` (≤ 3 live, ordered by id, audio URL from `content_assets`).
- [ ] B7.2 `handlers/pp_handler.go`: `GET /pp/packs/latest`, `/pp/templates`, `/pp/ideas`, `/pp/riddles`.
- [ ] B7.3 Tests `tests/api/pp_library_test.go`: no pack → `data: null`; `locked` for free vs Premium; riddle age filter; only live.

### B8. Maps
- [ ] B8.1 `services/pp_map_service.go`: `List` (+ `deleted`), `Create` (idempotent id, template doc build from the latest pack, map limit via `EntitlementService.HasActiveSubscription`, premium template, child ownership), `Get`, `Save(userID, id, ifMatch, raw)` (`ParseDoc` + `ValidateDoc`; `UPDATE … WHERE id=? AND account_id=? AND rev=?`; 409 with server copy; derive `name`, `layers`, `pack_version`; call `RecheckHunts`), `Delete` (soft delete; revoke shares; delete hunts and clues; enqueue voices).
- [ ] B8.2 Handlers: `GET/POST /pp/maps`, `GET/PUT/DELETE /pp/maps/{id}` (`MaxBytesReader` 64 KiB; DELETE gated), `GET /pp/maps/{id}/hunts`.
- [ ] B8.3 Tests `tests/api/pp_maps_test.go`: template create; idempotent create; `ID_CONFLICT`; free limit; premium template; PUT ok; stale rev 409 body; 428; `DOC_INVALID` cases; 413; delete needs gate; `deleted` list.

### B9. Hunts
- [ ] B9.1 `services/pp_hunt_service.go`: `Create`, `Get`, `ListForMap`, `Save` (structural checks; replace clues in one transaction with the deferred unique; keep voice columns for surviving ids; enqueue voices of removed clues; `Validate` save mode; store normalised fields; status rules in api-contract), `Ready`, `Delete`.
- [ ] B9.2 Handlers: `POST /pp/maps/{id}/hunts`, `GET/PUT/DELETE /pp/hunts/{id}`, `POST /pp/hunts/{id}/ready` (`MaxBytesReader` 32 KiB on PUT; gate on writes).
- [ ] B9.3 `RecheckHunts(tx, mapID)` and `RecheckForComponents(tx, ids)`: ready hunts failing → `needs_review`, failing clues `needs_move`; push `pp_hunt_needs_review` once per hunt.
- [ ] B9.4 Tests `tests/api/pp_hunts_test.go`: draft saved with problems; ready refused per problem code (subtests); server overwrites `crosses_door`/`anchor_item`/`room_id`; `KIND_NOT_AVAILABLE`; free `PREMIUM_REQUIRED`; downgrade keeps ready hunt playable; map change → `needs_review`; hunt 409; `MAP_REV_STALE`.

### B10. Voice and media
- [ ] B10.1 `services/pp_voice_service.go`: `Upload` (ownership join `pp_clues → pp_hunts.account_id`, `InspectADTS(…, 30500)`, server key `pp/voice/{account}/{hunt}/{clue}/{16 hex}.aac`, private Put, update clue, enqueue old key, hunt `ready → draft`), `Delete`, `URL` (purpose token `pp_media`, 10 min), `Serve(token)` (prefix `pp/voice/` or `pp/share/` only).
- [ ] B10.2 Handlers: `POST/DELETE/GET /pp/clues/{id}/voice` (multipart, `MaxBytesReader` 200 KiB), `GET /pp/media/{token}` (no JWT; headers per D-VOICE).
- [ ] B10.3 Tests `tests/api/pp_voice_test.go`: upload ok; MP4, MP3, too long, too short, too large; other account's clue 404; key format; token expiry; wrong prefix; replace enqueues old key.

### B11. Plays and trophies
- [ ] B11.1 `services/pp_play_service.go`: `StartOwner`, `StartGuest`, `Progress`, `Finish`, `Trophies` per api-contract.
- [ ] B11.2 Handlers: `POST /pp/hunts/{id}/plays`, `POST /pp/shares/{id}/plays`, `POST /pp/plays/{id}/progress`, `POST /pp/plays/{id}/finish`, `GET /pp/trophies`.
- [ ] B11.3 Tests `tests/api/pp_plays_test.go`: hunt not ready 409; guest needs approval; `found` never decreases; finish idempotent; trophy number.

### B12. Sharing
- [ ] B12.1 `services/pp_transcriber.go`: `Transcriber` interface, `NoTranscriber`, `ErrTranscriberUnavailable`; registry wires `NoTranscriber`.
- [ ] B12.2 `services/pp_share_service.go`: `Create` (D-SHARE step 1), `activate(tx, share)`, `NewCode`, `List`, `Get`, `Invite`, `Decide`, `Revoke`, `Lookup` (per-account failures `pp:lookupfail:{user}`, lock `pp:lookuplock:{user}`, per-IP counter; uniform `CODE_INVALID`), `Join` (purpose token `pp_lookup`, 5 min), `Received`, `Accept`, `Leave`, `Snapshot` (adds 10-min voice URLs and riddle audio URLs), `Links`, `DeleteLink`; code hash per M14.
- [ ] B12.3 `services/pp_hold_service.go`: hold creation; `Decide(adminID, holdID, decision)` in one transaction (snapshot field update, share voice deletion on hide, activation when the last hold closes, audit, owner push).
- [ ] B12.4 Handlers for every sharing route in api-contract (gate, flag `pp_sharing`, rate limits).
- [ ] B12.5 Tests `tests/api/pp_share_test.go`: lifecycle create → active → lookup → join → approve → snapshot → guest play → revoke → 410; `pending_review` has no code; activation after the last hold; nickname-off sanitising; full-name label removed; max 5; 20 open requests; direct send + accept; link removal both sides; leave; new code invalidates old; `SHARE_LIMIT`; flag off.

### B13. Admin API
- [ ] B13.1 `services/pp_admin_service.go` + `handlers/admin_pp_handler.go`: components (list with usage counts cached 10 min, create, get, update, SVG upload via `CheckSVG` → public key `pp/svg/{sha256}.svg`), bases, unsafe-impact.
- [ ] B13.2 Packs: `ValidatePack()`, `PublishPack(adminID, confirm)`: zip in memory (`archive/zip`, only `manifest.json` and `svg/{id}.svg`), size cap, SHA-256, public Put `packs/komponen/v{n}.zip`, insert `pp_packs`, `RecheckForComponents` for components whose `unsafe` turned on vs the previous manifest (needs `confirm_unsafe_changes`), audit, `SendDataToTopic("pp_pack", …)`.
- [ ] B13.3 Riddles (filter, `VOICE_REQUIRED`), templates (`ValidateDoc`), ideas, stats (SQL counts only), holds list/get (audited read)/decide, admin media token (purpose `pp_admin_media`, bound to the admin id).
- [ ] B13.4 Feature roles: `GET /admin/me/feature-roles`, `PUT /admin/admins/{id}/feature-roles` (core `publisher`; comment that `admin` must be accepted once `feat/backoffice-roles` merges), audit.
- [ ] B13.5 Tests `tests/api/pp_admin_test.go`: role matrix for every admin route; SVG reasons; published zip entries and hashes match the manifest; unsafe change needs confirm and marks hunts; riddle live without voice 422; riddle containing "tangga" 422; hold allow/hide effects; stats counts.

### B14. Jobs
- [ ] B14.1 `services/pp_jobs.go`: `PpJobs.RunOnce(now)` every 5 min from `main.go` (same pattern as `startReportJobs`): end expired shares, clear expired codes, process `pp_blob_deletions` (batch 100, `not_before = now + 2^attempts min`, give up at 10 with `slog.Error` naming only the row id), hard-delete maps 30 days after `deleted_at`.
- [ ] B14.2 Tests `tests/db/pp_jobs_test.go`: expiry transitions, blob retries with a fake `PrivateStore`, map purge.

### B15. Notifications
- [ ] B15.1 `services/notification_service.go`: `SendDataToTopic(topic, data)` (no `notification` block, `android.priority: "normal"`); `services/pp_push.go` helpers with the api-contract texts.
- [ ] B15.2 Test in `services/notification_service_test.go`: payload has no `notification` key.

### B16. Account deletion
- [ ] B16.1 `services/account_deletion_service.go`: D-DEL block (voice keys → `pp_blob_deletions`, then deletes in FK-safe order).
- [ ] B16.2 Tests: extend `services/account_deletion_service_test.go`; add `tests/db/pp_account_deletion_test.go` (owner with map/hunt/voice/share/members/link, guest membership; no `pp_*` row left; keys queued).

### B17. Wiring
- [ ] B17.1 `routes/router.go`: register every route of api-contract with JWT, `RequireFlag`, `RequireParentGate`, `UserRateLimit` as listed; admin routes with `RequireAdminFeatureRole`. Add `X-Parent-Gate` and `If-Match` to CORS `AllowHeaders`, `ETag` to `ExposeHeaders`.
- [ ] B17.2 `registry/registry.go`, `main.go`: services, `PrivateStore` (config validated at startup), `NoTranscriber`, `PpJobs`.
- [ ] B17.3 `routes/router_test.go`: table asserting every gated route carries the gate middleware (S4) and every admin pp route a feature role (S13).

### B18. Contract
- [ ] B18.1 `openapi.yaml`: every route with request/response schemas, error codes, `X-Parent-Gate` and `If-Match` parameters. `tests/contract` passes in both directions.

### B19. Security tests
- [ ] B19.1 `tests/security/pp_test.go`: every backend test named in test-matrix.md §3.

### B20. Handoff (backend)
- [ ] B20.1 Before the PR: `gofmt -l .` empty; `make lint`; `go build ./...`; `make test-fast`; `make test-all` (coverage ratchet must not drop; `make coverage-baseline` only after an intentional rise).
- Commands and local services:
  - Unit suites, no Docker: `go test ./petualangan/... ./handlers/... ./services/... ./middlewares/... ./utils/... ./routes/... ./storage/...`
  - Everything: `make test-fast` (= `go test ./...`). `tests/db`, `tests/api`, `tests/contract`, `tests/security` start Postgres 15 and Redis through testcontainers. **Docker is running in this environment** (engine 29.4.0; `postgres:15-alpine`, `redis:7-alpine` cached) and `go test ./tests/db/ ./tests/api/ ./tests/contract/ ./tests/security/` (subsets) passed on this worktree before the change.
  - `make test-all` needs `gotestsum` v1.13.0 — **not installed here** (`go install gotest.tools/gotestsum@v1.13.0`) — and `golangci-lint` (2.14.0 installed here; CLAUDE.md pins 2.13.2; CI decides).
  - `make test-e2e` builds the backoffice too; not required for this change.
  - Toolchain here: Go 1.27.1 (go.mod says 1.25).

## WP-O. Backoffice (`arunika-backoffice_pp`)
- [ ] O1.1 Copy the backend `openapi.yaml` to `src/test/contract/openapi.yaml` (or hand-add the pp paths until the backend PR merges; the sync workflow refreshes it); `src/test/contract/apiPaths.test.ts` passes.
- [ ] O1.2 `src/api/pp.ts`: typed functions for every `/admin/pp/*` route plus `GET /admin/me/feature-roles` and `PUT /admin/admins/{id}/feature-roles`; `src/test/api/pp.test.ts` with `axios-mock-adapter` (paths, bodies, error mapping).
- [ ] O1.3 `src/store/authStore.ts`: `featureRoles: string[]` loaded after login and refresh; hook `useHasFeatureRole(role)`; tests in `src/test/store/`.
- [ ] O2.1 `src/components/AppLayout.tsx`: menu group `pp` "Peta Petualangan" with `/pp/komponen` "Komponen peta" and `/pp/konten` "Teka-teki dan template" (pp_content), `/pp/berbagi` "Berbagi dan laporan" (pp_content or pp_moderator; badge = open holds for moderators); add `pp` to `defaultOpenKeys`.
- [ ] O2.2 `src/App.tsx`: routes `pp/komponen`, `pp/konten`, `pp/berbagi`; admins without the role see "Tidak punya akses".
- [ ] O3.1 `src/pages/pp/KomponenPage.tsx`, `ComponentDetailPanel.tsx`, `ComponentPreview.tsx` (design p12): group tabs with counts; tiles (art via `<img>` of a blob URL, size "2×1" or "garis", "dipakai {n}", "TIDAK AMAN"); panel fields and toggles incl. "Menghalangi" (M17); SVG upload (client pre-check ≤ 40 KB, `.svg`), server reasons mapped to Indonesian; unsafe-impact fetched when "Area tidak aman" is switched on; "Periksa paket" (dry run, errors listed) and "Terbitkan paket v{n}" (confirm modal listing unsafe changes and hunt counts); style-guide note.
- [ ] O3.2 `src/pages/pp/KontenPage.tsx`, `RiddleDrawer.tsx`, `TemplateDrawer.tsx`, `IdeaDrawer.tsx` (design p09): three tabs, status tags "Aman"/"Perlu suara"/"Draf"/"Disembunyikan", riddle voice through the existing asset upload (`src/api/assets.ts`, kind `audio`), filter errors inline; template doc as JSON in a textarea with server problems by path; idea steps editor; safe-area rules text.
- [ ] O3.3 `src/pages/pp/BerbagiPage.tsx` (design p10): period 7/30/90 days, KPI cards, hold queue oldest first with reason tags, text or `<audio controls>` for voice holds, "Sembunyikan teks" / "Izinkan" and the result row; explanatory text.
- [ ] O3.4 Admins screen `src/pages/settings/RolesPage.tsx`: `pp_content` / `pp_moderator` checkboxes, enabled only for publishers.
- [ ] O4.1 Tests `src/test/pages/PpKomponenPage.test.tsx`, `PpKontenPage.test.tsx`, `PpBerbagiPage.test.tsx`, `PpMenu.test.tsx`, `ComponentPreview.test.tsx` (SVG only through `img`; no `dangerouslySetInnerHTML`, no inline `<svg>` from data), admins roles test.
- [ ] O5 Handoff (backoffice): Node 22 (`.nvmrc`; v22.23.2 present here). `npm ci`; `make test-fast` (Vitest, no services); `make test-all` (= lint + `tsc -b --noEmit` + coverage + ratchet; keep `coverage-baseline.json`); `npm run build` and keep `bundle-baseline.json` (`scripts/prerelease_check.sh`); `npm run e2e` (Playwright) needs the backend E2E stack (`make e2e-hold` in the backend) and is not required here.

## WP-A. App (`arunika_app_pp`)

### A1. Setup
- [x] A1.1 `pubspec.yaml`: add `flutter_svg` (^2.0) and `flutter_tts` (^4.x); assets `assets/pp/`.
- [x] A1.2 `lib/core/feature_flags/feature_flags_notifier.dart`: `FeatureFlag.petaPetualangan = 'peta_petualangan'`, `FeatureFlag.ppSharing = 'pp_sharing'`, both in `failClosed`, getters; test in `test/core/feature_flags/`.
- [x] A1.3 `lib/constants/api_paths.dart`: every app path of api-contract plus `parentGateChallenge`, `parentGateVerify`. Copy the backend `openapi.yaml` to `test/contract/openapi.yaml`; `test/contract/api_paths_contract_test.dart` passes.

### A2. Server parent gate (shared)
- [x] A2.1 `lib/core/parent_gate/parent_gate_api.dart`, `server_parent_gate.dart` (`ensureToken(BuildContext)`, in-memory token, 60 s margin, `invalidate()`, sets `ParentalGateSession.passed = true`), `server_parent_gate_screen.dart` (looks like `ParentalGateScreen`, server question, "Jawaban kurang tepat. Coba lagi.", locked "Coba lagi dalam {m} menit").
- [x] A2.2 Dio helper adding `X-Parent-Gate`, and a retry-once wrapper on 403 `PARENT_GATE_REQUIRED`.
- [x] A2.3 Tests `test/core/parent_gate/server_parent_gate_test.dart` (reuse, expiry, retry on 403, locked message) and a widget test of the screen.

### A3. Domain (pure Dart, `lib/features/peta_petualangan/domain/`)
- [x] A3.1 Copy `petualangan/testdata/*.json` from the backend to `test/fixtures/pp/` and `petualangan/clue_filter_words.json` to `assets/pp/clue_filter_words.json` byte for byte; `test/features/peta_petualangan/fixtures_pin_test.dart` with the same SHA map as the Go pin test; `scripts/sync-pp-fixtures.sh` copies from `../arunika-backend/petualangan/` and prints hashes.
- [x] A3.2 `map_doc.dart`, `layer.dart`, `door.dart`, `component.dart`: strict `fromJson` (unknown key → error), `toJson` with stable key order; `doc_validator.dart` (D-DOC, same codes as Go).
- [x] A3.3 `raster.dart`, `hunt.dart`, `clue.dart`, `hunt_validator.dart` (D-VAL port).
- [x] A3.4 `clue_filter.dart` (D-FILTER port; loads the bundled word file; tests load it from `assets/` path).
- [x] A3.5 `map_merge.dart` (D-MERGE).
- [x] A3.6 `svg_allow_list.dart` (D-PACK rules with package `xml`; DOCTYPE/ENTITY rejected before parsing; add `xml` as a direct dependency if it is only transitive).
- [x] A3.7 `play_machine.dart` (D-PLAY, pure, clock injected).
- [x] A3.8 `idea_apply.dart` (R3.9 placement rule).
- [x] A3.9 Tests in `test/features/peta_petualangan/domain/`: `hunt_validator_fixtures_test.dart` (all 60), `clue_filter_fixtures_test.dart`, `doc_validator_fixtures_test.dart`, `svg_allow_list_test.dart`, `map_merge_test.dart` (fixtures + properties merge(B,L,B)=L and merge(B,B,S)=S), `play_machine_test.dart`, `idea_apply_test.dart`, `raster_test.dart`.

### A4. Data (`lib/features/peta_petualangan/data/`)
- [x] A4.1 `pp_db.dart`: `sqflite` database `pp.db` v1: `maps(id PK, doc TEXT, base_doc TEXT, base_rev INT, dirty INT, deleted INT, updated_at TEXT)`, `hunts(id PK, map_id, json TEXT, rev INT, dirty INT, downloaded INT)`, `play_state(hunt_key PK, json TEXT)`, `media(key PK, path, kind, expires_at)`, `kv(k PK, v)`; injectable factory for `sqflite_common_ffi` tests.
- [x] A4.2 `pp_api.dart` (Dio, every route, 409 body parsing, error-code mapping to `PpApiError`).
- [x] A4.3 `map_store.dart`, `map_sync.dart` (autosave ≤ 1 s debounce; sync triggers of R2.8; merge on 409; retry once; offline-created maps posted with `doc`; `deleted` list).
- [x] A4.4 `pack_cache.dart` (D-PACK app rules; bundled pack; keep two versions; Wi-Fi check with `connectivity_plus`; 6 h throttle); `assets/pp/pack_bundled.zip` built by `scripts/build_pp_placeholder_pack.dart` from `assets/pp/placeholder/*.svg` (simple shapes per component id, each passing the allow-list), version 0. Note: the zip is downloaded into memory (3 MiB cap) and read with a bounded inflate, not through a temp file.
- [x] A4.5 `hunt_repository.dart` (gate-aware save/ready/delete; downloads clues, riddle audio and voices of ready hunts to `getApplicationSupportDirectory()/pp_media/`).
- [x] A4.6 `share_store.dart` (AES-GCM via `cryptography`, key `pp_share_key_v1` in `flutter_secure_storage`; stores `access_until`; `purgeExpired(now)` on every hub open; purge on 404/410).
- [x] A4.7 `play_queue.dart` (queued play calls in `kv`, retried when online).
- [x] A4.8 `pp_wipe.dart` `wipePpData()`; call it in `lib/presentation/screens/profile/profile_screen.dart` next to `wipeMomenData()`; on logout delete received snapshots.
- [x] A4.9 Tests: `pp_db_test.dart`, `map_sync_test.dart` (409 merge + retry; second 409 leaves dirty; offline create), `pack_cache_test.dart` (every S9 case with zips built in the test), `share_store_test.dart` (ciphertext on disk; offline expiry purge; 410 purge), `hunt_repository_test.dart`, `pp_api_test.dart`.

### A5. Rendering (`lib/features/peta_petualangan/render/`)
- [x] A5.1 `svg_cache.dart` (allow-list check then `vg.loadPicture`; one `PictureInfo` per component per pack), `layer_painter.dart` (order of pp-map-editor "Map rendering"; sort by `y+h`), `path_spline.dart` (Catmull-Rom, edge + fill), `map_canvas.dart` (gestures, hit tests, Semantics), `tilt_view.dart`, `layer_transition.dart`.
- [x] A5.2 Raster fallback `PpRender.rasterLayers` (cache a layer as `ui.Image`; enable if 0.1 says so).
- [x] A5.3 Tests `map_canvas_test.dart` (depth order through a recording canvas, Semantics labels, only the active layer painted, play mode receives no hidden pins), `path_spline_test.dart`.

### A6. Hub, Belajar card, new map
- [x] A6.1 `lib/presentation/screens/belajar/belajar_hub_screen.dart`: `_PetaCard` (menu key `BelajarMenuKey.peta = 'peta'` in `lib/data/repositories/category_repository.dart`, flag getter, subtitle "{n} perburuan siap"); `belajar_tab.dart`: `BelajarDestination.peta` pushes `PpBerandaPage`.
- [x] A6.2 `ui/pp_beranda_page.dart` (p00) + `bloc/hub_cubit.dart` (maps, ready hunt, trophies, received hunts; sharing parts hidden when the flag is off).
- [x] A6.3 `ui/pp_baru_page.dart` (p08): template cards with layer badges and Premium lock (G20); name with defaults; "Mulai menggambar bersama"; locked → gate → `/premium`; free map-limit message.
- [x] A6.4 Tests `pp_beranda_page_test.dart`, `pp_baru_page_test.dart`, `belajar_peta_card_test.dart` (flag off hides the card).

### A7. Drawing (`ui/pp_gambar_page.dart`, `bloc/map_editor_cubit.dart`)
- [x] A7.1 Cubit: layer, turn, tab, selected component, ops log (50), placement (nearest free cell by rings of Chebyshev distance, row-major tie-break), move, rotate, delete, rename room/label, paths (RDP 0.6, connect snap ≤ 1 cell), strokes, add layer (R1.6, creates a door), autosave.
- [x] A7.2 UI (p01): header with save state, layer switch with counts, turn switch with colours, map card, prompts (`data/pp_tts.dart` wrapping `flutter_tts`, `id-ID`, text-only fallback), tool tabs per layer, palette, undo, unsafe hatching + toast, house tap opens inside, "Selesai menggambar? Buat perburuan →".
- [x] A7.3 Tests `map_editor_cubit_test.dart`, `pp_gambar_page_test.dart`.

### A8. Hunt editor (`ui/pp_buat_hunt_page.dart`, `bloc/hunt_editor_cubit.dart`)
- [x] A8.1 Gate on open; pins with local validator feedback and reasons; clue list "DALAM · ROOM"; riddle suggestions (`GET /pp/riddles`, age from the first child's birth date); record (`record` `AudioEncoder.aacAdts`, 32 kbps, mono, 16 kHz, 30 s auto-stop; hidden in role-swap) or type; door prefix display; checklist (four labels of R3.8); hunt ideas; save/ready with server problems mapped to Indonesian; free limit → gate → `/premium`; "Pindahkan titik ini" for `needs_move`; offline notice "Perlu internet untuk menyimpan perburuan". Note: `record` 7.2.0 has no `aacAdts`; `aacLc` is streamed into memory, which Android frames as ADTS. Not yet checked on a device; iOS unverified.
- [x] A8.2 Tests `hunt_editor_cubit_test.dart`, `pp_buat_hunt_page_test.dart`, `role_swap_no_record_test.dart`.

### A9. Play and end (`ui/pp_main_page.dart`, `ui/pp_harta_page.dart`, `bloc/play_cubit.dart`)
- [x] A9.1 `PlayCubit` wraps `PlayMachine`, persists `play_state`, queues play calls; the map receives only D-PLAY inputs.
- [x] A9.2 UI (p03): progress header, layer label, 2D/3D toggle, door banner, clue card (≥ 20 sp; "Dengar" via `just_audio` or TTS; "Bantuan gambar" 160 px), "Ketemu!" / "Buka harta!", confirm sheet with "Belum" / "Benar!".
- [x] A9.3 End screen (p04): `confetti`, texts, sticker + trophy number, "Gantian…", "Main lagi", "Ajak teman main" (gate; hidden for received hunts or flag off). `TrophySink` interface + `LocalTrophySink`; copy "Masuk ke koleksi harta · harta ke-{n}" (G7).
- [x] A9.4 Tests `play_cubit_test.dart` (resume after kill with a fresh cubit on the same DB; next-day restart; cross-door), `play_semantics_test.dart`, `pp_main_page_test.dart`, `pp_harta_page_test.dart`, `no_paywall_on_child_screens_test.dart`.

### A10. Sharing (`ui/pp_bagikan_page.dart`, `ui/pp_gabung_page.dart`, `bloc/share_cubit.dart`, `bloc/join_cubit.dart`)
- [x] A10.1 Share (p05): gate; shared / never-shared lists; nickname switch; local filter pre-check; create; code digits, "Buat kode baru", 24 h / 5 families text; `pending_review` "Menunggu pemeriksaan tim arunika"; friends from `/pp/family-links` with "Kirim"; current shares with members, approve/decline, play counts, "Cabut"; "Akses berakhir otomatis 7 hari setelah dibagikan." (G11); consent strings in `ui/pp_strings.dart` marked `// LEGAL REVIEW REQUIRED (G6)`.
- [x] A10.2 Join (p06): gate; six code boxes with keypad (keys ≥ 44 px); lookup → preview; family label; "Minta izin ke orang tua {from}" → waiting → approved → "Mulai berburu"; `CODE_INVALID` "Kode tidak ditemukan atau sudah tidak berlaku"; `CODE_LOCKED` "Terlalu banyak percobaan. Coba lagi dalam 1 jam."
- [x] A10.3 Received hunts: hub list, snapshot download into `ShareStore`, play via `PlayCubit` with guest play routes, read-only (R5.8).
- [x] A10.4 Push: `lib/services/push_link.dart` `PushLinkType.pp` (targets share, received, hunt, pack) and routing in `lib/services/push_notification_service.dart`; subscribe to topic `pp_pack` while the flag is on.
- [x] A10.5 Tests `share_cubit_test.dart`, `join_cubit_test.dart`, `pp_bagikan_page_test.dart`, `pp_gabung_page_test.dart`, `received_read_only_test.dart`, pp cases in `test/services/push_link_test.dart`.

### A11. DI
- [x] A11.1 `lib/di/locator.dart`: register `PpDb`, `PpApi`, `MapStore`, `MapSync`, `PackCache`, `HuntRepository`, `ShareStore`, `PlayQueue`, `ServerParentGate`, `PpTts` and cubit factories; update the locator test in `test/di/`.

### A12. Theme and accessibility
- [x] A12.1 Feature tint `#FFF3D1`, ink `#8A6400`, app orange main buttons 52–56 px high, tap targets ≥ 44 px, Poppins ≤ 700, a semantic label on every interactive element; read `docs/design-system.md` and `docs/ui-rules.md` first.

### A13. Handoff (app)
- [ ] A13.1 `make analyze`, `make test-fast`, `make test-all` (coverage must not drop below `coverage-baseline.json`). Status: analyze clean, all tests pass; `lib/di` is 53.7% against a 69.0% baseline, as it already was before this change (53.8% at ed207d9), so this stays open.
- [x] A13.2 Pin test green after any fixture copy; hashes equal the backend's.
- [ ] A13.3 `flutter build apk --release --split-per-abi`; compare with the `apk-size-optimization` budget; record in the PR. Status: release split APKs build (arm64 81.9 MB, armv7 72.4 MB, x86_64 86.3 MB; debug-signed, no key.properties here). The spec states no size number; recording in the PR is still to do.
- Commands and local services: Flutter 3.44.4 is installed here. `make deps`; `make analyze`; `make test-fast` (`flutter test`; no services; database tests use `sqflite_common_ffi`); `make test-all` needs `tojunit` (`dart pub global activate junitreport`; present in `~/.pub-cache/bin` here but not on PATH: `export PATH="$PATH:$HOME/.pub-cache/bin"`) and runs `scripts/coverage_ratchet.py`. `integration_test/` and Patrol need a device and a backend; not required for this change.
