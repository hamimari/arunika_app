## Why
Children ask "itu apa?" about everything outside and parents often don't know. General photo apps answer in adult language, guess confidently when wrong and never warn that a caterpillar or wasp should not be touched. The PRD "Tanya Alam" (Nov 17, 2026, https://claude.ai/artifact/G3THiLLTQPgEK7QAdXz7Yn) lets a child photograph an animal or plant, hear what it is in simple Indonesian with three facts and a safety message, and keep it as a sticker in Jurnal Alam. The RFC of the same date (https://claude.ai/artifact/XU8BqCf4WXNFNfVzYmR9L5) describes a `nature` module in the backend, a feature in the app and an area in the backoffice.

The core rule of both documents: **AI decides which species it is; the words a child hears come only from a reviewed species library or a safe group template.** Safety is decided by the most dangerous likely candidate, not only the top answer.

## What Changes
- **Backend (`arunika-backend`)**
  - **Remove the legacy badges** (V9 `badges`, V10 `user_badges`, `models/badge.go`, `models/children_badges.go`, `BadgeService`, `GET /badges`, `/admin/content/badges`, the award calls in tracing and counting, the account-deletion entry). Replace them with a new badge system for children (`badges` with a rule, `child_badges`), managed in the backoffice. Tanya Alam is its first user.
  - New migration with `species`, `species_versions`, `species_lookalikes`, `group_templates`, `identifications`, `journal_entries`, `missions`, `child_missions`, `nature_quota`, `refused_captures`, `provider_calibrations`, `nature_settings`, `child_card_finds`, `nature_template_counts`, and the `tanya_alam` feature flag (off).
  - `nature` package: a `Provider` interface with a Pl@ntNet adapter (plants) and a BioCLIP 2 adapter. BioCLIP 2 is self-hosted and MIT-licensed. It handles animals and insects, and it is the plant fallback. It classifies only against the reviewed species library plus group prompts. `Identify` routes by group hint, calls the primary provider plus one fallback, calibrates, maps to the library, assigns a band, applies the strictest safety and logs.
  - New `nature-clip` Python service (onnxruntime, CPU, capped at 2 GB and 1.5 CPUs on the 2 vCPU / 8 GB VPS) with its Dockerfile, added to docker-compose and the VPS deploy.
  - Tanya Alam is a **paid feature with no free trial**: an access check on upload and identify, a monthly Play subscription product (also included in Akses Premium), and the Tanya Alam terms with a `TANYA_ALAM` consent recorded at purchase.
  - App API: config, signed upload, identify, pick, wrong, journal (idempotent save with rewards), mission claim. Upload and identify require Tanya Alam access (its own subscription or Akses Premium) and the current `TANYA_ALAM` consent.
  - Quota for buyers (30/day, reset 00:00 WIB, refunded when every provider fails), Redis caps per account and device (60/day), daily cost alert, kill switch, Pl@ntNet free-tier guard (500/day).
  - Workers: purge temp photos after 24 h, reduce `identifications.candidates` after 90 days.
  - Backoffice API: species library and editor with submit → approve and a change log, writing queue, quality and cost, settings, badges, evaluation runs.
- **Backoffice (`arunika-backoffice`)**: a "Tanya Alam" menu with Pustaka spesies, Edit spesies (live app preview, **audio as URLs** with stale-clip markers, look-alikes, Kartu Koleksi link), Antrean tulis, Mutu dan biaya, Pengaturan and Evaluasi. A new Lencana page replaces the old Badges page.
- **App (`arunika_app`)**: Tanya Alam behind the `tanya_alam` flag:
  - camera with on-device face, blur and "is it nature" checks, and an offline upload queue
  - result screen: three confidence bands, danger banner read first, "Panggil Ayah atau Ibu" sound, first-aid card, "Bukan ini?"
  - Jurnal Alam with stickers, filters, levels, badges and weekly missions
  - the Kartu Koleksi "sungguhan!" screen
  - a locked preview for non-buyers, and the Tanya Alam purchase screen with terms and a consent checkbox, behind the parental gate
  - Belajar hub card and Beranda featured card

## Follow-up change: `add-tanya-alam-parent-view` (separate MR)
These move out of this change:
- the parent journal (week numbers, danger list, "Yang didengar hamiz", "Ajak ngobrol")
- parent settings (cloud photos, place labels, call sound, gallery pick, danger push)
- the instant danger push and the weekly Sunday push
- delete one or all finds, and PDF export
- the Beranda "Jurnal Alam hamiz" parent card and Profil → child → Jurnal Alam

This change still **records** every danger event and refused capture, so the parent view can show history from day one. Until the follow-up ships, defaults apply: no cloud photos, call sound on, gallery pick off, place labels on. Account deletion removes all Tanya Alam data.
**Rollout gate:** the closed beta with families waits for the parent view. PRD R4.6 (every danger event visible to the parent) is a MUST.

## Scope decisions
The RFC was written against an assumed schema. These decisions map it onto the `cart` branch (full table in `design.md`):
- **Child identity uses the repo pattern `/children/:childId/nature/...`**, checked against the parent JWT.
- **Kartu Koleksi `organisms` = `ar_cards`, and `owned_cards` = `user_entitlements` (via `product_ar_cards`) or `ar_cards.is_free`.** The "Penemu" mark goes in a new `child_card_finds` table, because entitlements belong to the account.
- **The parental gate stays on the device.**
- **Backoffice roles come from `update-backoffice-roles`.** A `reviewer` writes and submits species. An `approver` (or `admin`) approves them and makes them live. That change lands first.
- **Voice comes as URLs.** Staff make the clips with their own TTS app or a recording and paste the URLs into the backoffice; the system has no TTS. Approval is blocked while a clip is stale or missing. A template answer plays the group template's clips, and an unknown species name is shown as text only.
- **Paid only, consent at purchase.** No free tier and no trial. The Tanya Alam terms are shown and accepted on the purchase screen (behind the parental gate) and stored as a `TANYA_ALAM` consent. The Kebijakan Privasi and other users' consent are untouched. The product is a monthly subscription (new `feature_subscriptions` table, Play product) that Akses Premium also includes; Premium subscribers accept the terms the first time they open it.
- **Animals and insects use self-hosted BioCLIP 2 at launch, so there is no per-photo cost.** Paid specialists (Kindwise insect.id, Pl@ntNet Pro) are added when usage grows.
- **App code follows the repo layout** (`lib/data/...`, `lib/core/tanya_alam`, `lib/presentation/screens/tanya_alam`).
- **In scope:** PRD MUST requirements except the parent-view items above, plus the SHOULD items (offline queue, place labels, "is it nature", missions, levels, badges, hint stickers, evaluation run). **Out of scope:** FUTURE items, BioCLIP self-hosting, GPS, sharing.

## Impact
- Affected specs (new): `nature-recognition`, `nature-species-library`, `nature-journal`, `nature-privacy`, `child-badges`, `tanya-alam-app`, `tanya-alam-backoffice`.
- Affected specs (removed behaviour, no existing spec): the legacy `/badges` and `/admin/content/badges` endpoints.
- Affected code:
  - `arunika-backend`: `db/migrations/V72__tanya_alam_and_badges.sql`; removal of the legacy badge files; `models/nature.go`, `models/badge.go` (new); `nature/` package; `services/nature_*.go`, `services/badge_service.go` (new); handlers; `routes/router.go`; `storage/storage.go` (signed PUT, get, delete, copy); `main.go` (workers); `openapi.yaml`; tests.
  - `arunika-backoffice`: `src/pages/tanya-alam/*`, `src/pages/content/BadgesPage.tsx` (rewritten as Lencana), `src/api/admin.ts`, nav and routes, Vitest.
  - `arunika_app`:
    - new dependencies: `camera`, `google_mlkit_face_detection`, `google_mlkit_image_labeling`, `image`, `sqflite`
    - new code: `lib/data/api/nature_api.dart`, models, repository, `lib/core/tanya_alam/*`, `lib/presentation/screens/tanya_alam/*`
    - changes: `belajar_hub_screen.dart`, `new_home_screen.dart`, `app_router.dart`, `locator.dart`, feature flags, camera permission text
- Not code, but blocks launch: the 500-photo evaluation set, the first 100 species with recorded audio (danger groups first), Pl@ntNet Pro once volume passes 500 plant photos a day, BioCLIP RAM, latency and accuracy on the evaluation set, the Tanya Alam terms text, and the product model and price.
