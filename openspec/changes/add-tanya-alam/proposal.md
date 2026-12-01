## Why
Children ask "itu apa?" about everything outside and parents often don't know. General photo apps answer in adult language, guess confidently when wrong and never warn that a caterpillar or wasp should not be touched. The PRD "Tanya Alam" (Nov 17, 2026, https://claude.ai/artifact/G3THiLLTQPgEK7QAdXz7Yn) lets a child photograph an animal or plant, hear what it is in simple Indonesian with three facts and a safety message, and keep it as a sticker in Jurnal Alam; parents see every find and every danger warning. The RFC of the same date (https://claude.ai/artifact/XU8BqCf4WXNFNfVzYmR9L5) describes a `nature` module in the backend, a feature in the app and an area in the backoffice.

The core rule of both documents: **AI decides which species it is; the words a child hears come only from a reviewed species library or a safe group template.** Safety is decided by the most dangerous likely candidate, not only the top answer.

## What Changes
- **Backend (`arunika-backend`)**
  - New migration with `species`, `species_versions`, `species_lookalikes`, `group_templates`, `identifications`, `journal_entries`, `missions`, `child_missions`, `nature_badges`, `nature_quota`, `refused_captures`, `provider_calibrations`, `nature_settings`, `child_card_finds`, `nature_template_counts`, and the `tanya_alam` feature flag (off).
  - `nature` package: `Provider` interface with Pl@ntNet, Kindwise insect.id and a pluggable general-vision adapter; `Identify` (route by group hint → primary + one fallback → calibrate → map to library → band → strictest safety → log).
  - App API: config, signed upload, identify, pick, wrong, journal (idempotent save with rewards), missions claim, parent summary, delete one/all, PDF export.
  - Quota (3/day free, 30/day Premium, reset at 00:00 WIB, refunded when every provider fails), Redis caps per account and device (60/day), daily cost alert, kill switch.
  - Workers: purge temp photos after 24 h, reduce `identifications.candidates` after 90 days, delete-all job, weekly Sunday 16:00 WIB summary push, instant danger push (max one per child per 10 min).
  - Backoffice API: species library + editor + submit/approve with change log, writing queue, quality and cost, settings, evaluation runs.
  - `openapi.yaml`, unit tests (router, strictest safety, band, calibration, adapters with recorded responses, quota race) and API tests.
- **Backoffice (`arunika-backoffice`)**: "Tanya Alam" menu with Pustaka spesies, Edit spesies (live app preview, audio upload, look-alikes, Kartu Koleksi link), Antrean tulis, Mutu dan biaya, Pengaturan, Evaluasi.
- **App (`arunika_app`)**: Tanya Alam behind the `tanya_alam` flag — camera with on-device face / blur / "is it nature" checks, upload queue, result screen (three confidence bands, danger banner read first, "Panggil Ayah atau Ibu" sound, first-aid card, "Bukan ini?"), Jurnal Alam with stickers, filters, levels, badges and weekly missions, Kartu Koleksi "sungguhan!" screen, parent journal behind the existing parental gate, parent settings and consent, Belajar hub card and Beranda cards.

## Scope decisions
The RFC was written against an assumed schema. These map it onto the `cart` branch (details and the full table in `design.md`):
- **Child identity uses the repo pattern `/children/:childId/nature/...`**, not an "active child header". Ownership of the child is checked against the parent JWT, as in Huruf / Angka / Growth.
- **Kartu Koleksi `organisms` = `ar_cards`; `owned_cards` = `user_entitlements` (via `product_ar_cards`) or `ar_cards.is_free`.** Entitlements are per parent account, so the "Penemu" badge lives in a new `child_card_finds(child_id, ar_card_id, found_at)` table instead of a column on `owned_cards`.
- **The parental gate stays on the device.** The backend has no `parent_gate_at` today; parent endpoints are protected by the parent JWT and the app shows them only behind `ParentalGateGuard`. Adding a server-side gate is out of scope.
- **Backoffice roles reuse `editor` (writer) and `publisher` (reviewer / approver)** instead of new `nature_writer` / `nature_reviewer` roles; admin-only pages use the existing admin check.
- **App code follows the repo layout** (`lib/data/api`, `lib/data/models`, `lib/data/repositories`, `lib/core/tanya_alam`, `lib/presentation/screens/tanya_alam`) instead of the RFC's `lib/features/tanya_alam/`.
- **Prices stay placeholders.** Premium is the existing `HasActiveSubscription`; no new product.
- **In scope:** all PRD MUST requirements and the SHOULD items (offline queue, place labels, "is it nature", missions, levels, badges, hint stickers, weekly push, evaluation run). **Out of scope:** the PRD's FUTURE items (several photos per question, English narration), self-hosted BioCLIP 2 (D9), GPS / map, sharing.

## Impact
- Affected specs (new): `nature-recognition`, `nature-species-library`, `nature-journal`, `nature-parent-privacy`, `tanya-alam-app`, `tanya-alam-backoffice`.
- Affected specs (modified): none. The Belajar hub, Beranda and parental gate get additive entry points only; `app-feature-flags` gains a key, which needs no spec change.
- Affected code:
  - `arunika-backend`: `db/migrations/V71__create_tanya_alam.sql`; `models/nature.go`; new `nature/` package (providers, router, calibration, safety, content resolution); `services/nature_*.go`; `handlers/nature_handler.go`, `handlers/admin_nature_handler.go`; `routes/router.go`; `storage/storage.go` (signed PUT URL, delete, prefix lifecycle); `main.go` (workers); `openapi.yaml`; tests.
  - `arunika-backoffice`: `src/pages/tanya-alam/*`, `src/api/admin.ts`, nav and routes, Vitest.
  - `arunika_app`: new deps `camera`, `google_mlkit_face_detection`, `google_mlkit_image_labeling`, `image`, `sqflite`, `flutter_tts` (template answers, see design); new `lib/data/api/nature_api.dart`, `lib/data/models/nature*.dart`, `lib/data/repositories/nature_repository.dart`, `lib/core/tanya_alam/*`, `lib/presentation/screens/tanya_alam/*`; changes to `belajar_hub_screen.dart`, `new_home_screen.dart`, `app_router.dart`, `locator.dart`, feature flags, `AndroidManifest.xml` / `Info.plist` camera permission text.
- Not code but blocking launch: the 500-photo evaluation set, the first 100 species entries (danger groups first), provider contracts and data terms (no training on children's photos), lawyer review of consent and terms. See open questions in `design.md`.
