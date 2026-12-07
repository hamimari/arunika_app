# Change: Add Peta Petualangan (picture maps and treasure hunts)

## Why
Children aged 3–8 love treasure hunts, but parents run out of ideas and screen time keeps children sitting. Peta Petualangan lets a child and a parent draw an illustrated map of their home (inside and outside), and then play treasure hunts on it: the parent hides spoken riddle clues and a small treat, the child walks from clue to clue, and a parent confirms each find. The phone is the map and the clue-giver; the play happens off-screen. Families can invite a known family to play a hunt in their home through arunika only, for a short time, with both parents approving.

Sources: `PRD — Peta Petualangan` (Nov 18, 2026: R1.1–R6.8, D1–D9, Limits/Premium, Privacy), `RFC — Peta Petualangan` (Nov 18, 2026) and the design screens p00–p12 (hub, draw map, create hunt, play, treasure found, share, join, components, new map, backoffice riddles/templates, sharing/reports, menu, components). All three documents were read as requirements; where they disagree with each other or with the code, design.md ("RFC/PRD vs code" and "Assumptions and gaps") records the resolution.

The RFC assumes a `/v1` prefix, BIGINT account ids, `/bo/v1` admin routes, a server-side parent gate, a private object store with signed URLs, a Jurnal Alam sticker type and server-side Indonesian speech-to-text. None of these exist on `feat/momen-tumbuh` (this change's base). This change builds on what exists and adds the missing pieces where safety needs them (server parent-gate token, private voice storage, per-feature admin roles). Every mismatch is in design.md.

## What Changes
**Backend (`arunika-backend`, branch `feat/peta-petualangan`)**
- Migration `V79__create_peta_petualangan.sql`: `pp_components`, `pp_bases`, `pp_packs`, `pp_templates`, `pp_riddles`, `pp_hunt_ideas`, `pp_maps`, `pp_hunts`, `pp_clues` (enum `pp_clue_kind` with phase-2 values reserved), `pp_plays`, `pp_shares`, `pp_share_members`, `pp_share_voices`, `pp_family_links`, `pp_clue_holds`, `pp_blob_deletions`, `admin_feature_roles`; seed 32 components, 4 templates, draft riddles and hunt ideas from the design; flags `peta_petualangan` and `pp_sharing` (both off).
- New package `petualangan/` (pure Go, no DB): map document schema validator, hunt validator (`Validate`), clue filter, grid rasteriser, SVG allow-list checker, ADTS audio inspector, snapshot sanitiser. Shared JSON fixtures pin identical behaviour with the Dart port.
- **Server parent gate** (new, reusable): `POST /parent-gate/challenge`, `POST /parent-gate/verify` issue a 10-minute `X-Parent-Gate` token bound to the user and session; middleware `RequireParentGate` protects every gate route.
- App API under `/pp/*` (JWT; gate where marked): packs, templates, ideas, riddles, maps (`If-Match` revisions, 409 with server copy), hunts (save, validate, ready), voice clues (API upload into a new private store, 10-minute signed media URLs), plays and trophies, shares (code, lookup, join, approve/decline, direct send to linked families, revoke, snapshot), family links.
- Private object store (`storage.PrivateStore`: Put/Get/Delete) for voice clues; blob deletion queue and job.
- Jobs: share expiry and code expiry, blob deletion, hunt re-check after an unsafe component is published.
- Pluggable `Transcriber` (default: none). Recorded voice in a share fails closed: held for moderator review.
- Admin API under `/admin/pp/*` with new per-feature roles `pp_content` and `pp_moderator` (`admin_feature_roles`, checked against the DB per request): components and SVG upload, base art, pack validate/publish, riddles (voice required before live), templates, hunt ideas, unsafe-impact count, share stats, hold queue.
- Account deletion removes every `pp_*` row of the account and queues its voice files for deletion.
- `openapi.yaml` rows for every new route.

**Backoffice (`arunika-backoffice`)**
- Menu group "Peta Petualangan": **Komponen peta** (grid with group tabs, detail panel, SVG upload with grid preview, unsafe-impact warning, validate and publish pack), **Teka-teki dan template** (tabs Teka-teki, Template peta, Ide perburuan; editor drawers), **Berbagi dan laporan** (counts-only stats, hold review queue with "Sembunyikan teks" / "Izinkan" and voice playback).
- Admins page: grant or remove `pp_content` / `pp_moderator` (publisher only). Menu entries show only for admins with the role.

**App (`arunika_app`)**
- Belajar card "Peta Petualangan" (flag `peta_petualangan`), hub (hunt ready to play, Peta kita, Main bareng teman, found treasures).
- New map from a template (Premium templates behind the gate), two layers joined at the front door, drawing together with turn colours, tool tabs, place/move/rotate, finger-drawn paths and fences, undo, unsafe markers, free colouring, offline autosave in `sqflite` with sync and merge.
- Map rendering with `flutter_svg` pictures painted by a `CustomPainter`, layer cross-fade, "Dunia 3D" tilt view.
- Hunt editor behind the server parent gate: pins on either layer, riddle suggestions, recorded or typed clues, door lines, unsafe radius, checklist, hunt ideas.
- Play: one clue at a time, parent confirmation, door banner, progress, resume the same day, offline, treasure screen with "Pemburu Harta" sticker, role swap, play again, invite a friend.
- Sharing (flag `pp_sharing`): what is and is not shared, nickname switch, 6-digit code, direct send, approvals, revoke; joining by code with preview and permission; received hunts encrypted at rest and deleted when access ends.
- Dart ports of the validator and clue filter, run against the shared fixtures.

**Out of scope:** Kartu and Alam clue types (enum values reserved only), resizing/adding rooms (R1.7), floors (R1.8), class codes (R5.9), true 3D, public galleries, chat, hunts spanning two maps, iOS release testing, background sync while the app is closed.

## Requirement coverage
| PRD item | Capability (spec delta) |
|---|---|
| R1.1–R1.6, D3, D4 | `pp-maps` |
| R2.1–R2.10, D2, D8 (render) | `pp-map-editor` |
| R3.1–R3.9, D5, D7 | `pp-hunts`, `pp-safety-validator` |
| R4.1–R4.10, D8 | `pp-play` |
| R5.1–R5.8, D6 | `pp-sharing`, `pp-clue-filter` |
| R6.1–R6.8, R2.9 | `pp-component-packs`, `pp-backoffice` |
| D1, Belajar entry, hub | `pp-hub` |
| D9, Limits/Premium | `pp-limits-premium` |
| Privacy, child safety | `pp-privacy` |
| RFC "gate" routes | `parental-gate` (ADDED: server gate token) |
| RFC roles `pp_content`, `pp_moderator` | `admin-feature-roles` |
| Account deletion | `account-deletion` (ADDED) |
| Flags | `app-feature-flags` (ADDED) |

## Impact
- Affected specs: new `pp-maps`, `pp-map-editor`, `pp-hunts`, `pp-safety-validator`, `pp-play`, `pp-sharing`, `pp-clue-filter`, `pp-component-packs`, `pp-backoffice`, `pp-hub`, `pp-limits-premium`, `pp-privacy`, `admin-feature-roles`; ADDED requirements in existing `parental-gate`, `account-deletion`, `app-feature-flags`.
- Depends on `add-momen-tumbuh` (base branch; `sqflite`, `record`, `cryptography`, `archive`, `connectivity_plus` already in the app). Not archived, so nothing is MODIFIED.
- Affected code:
  - `arunika-backend`: new `db/migrations/V79__create_peta_petualangan.sql`, `petualangan/` (domain package + `testdata/`), `models/pp.go`, `services/pp_*.go`, `services/parent_gate_service.go`, `handlers/pp_handler.go`, `handlers/admin_pp_handler.go`, `handlers/parent_gate_handler.go`, `middlewares/parent_gate.go`, `middlewares/admin_feature_role.go`, `middlewares/user_rate_limit.go`, `middlewares/feature_flag.go`, `storage/private.go`; changed `routes/router.go`, `registry/registry.go`, `main.go`, `storage/storage.go`, `services/account_deletion_service.go`, `services/notification_service.go` (data-only topic push), `models/feature_flag.go`, `openapi.yaml`, tests.
  - `arunika-backoffice`: new `src/api/pp.ts`, `src/pages/pp/`, changed `App.tsx`, `AppLayout.tsx`, admins page, `src/store/authStore.ts`, `src/test/contract/openapi.yaml`, tests.
  - `arunika_app`: new `lib/features/peta_petualangan/`, `lib/core/parent_gate/`, `assets/pp/`; changed `pubspec.yaml` (`flutter_svg`, `flutter_tts`), `belajar_hub_screen.dart`, `belajar_tab.dart`, `category_repository.dart` (menu key), `feature_flags_notifier.dart`, `api_paths.dart`, `push_link.dart`, `push_notification_service.dart`, `locator.dart`, `profile_screen.dart` (wipe on deletion), `test/contract/openapi.yaml`.
- Migration number V79: highest on every local and remote branch is V78 (`feat/momen-tumbuh`, this branch). Unmerged `origin/feat/tanya-alam` (V72–V74) and `origin/feat/backoffice-roles` (V71) already collide with merged numbers and must be renumbered above V79 when they merge (design.md, Risks).
- Privacy: home maps never contain photos, GPS or addresses; voice clues sit in a private bucket and leave it only through 10-minute signed URLs; shared snapshots strip names and expire after 7 days. Lawyer review of the sharing consent text is required before `pp_sharing` goes on.
