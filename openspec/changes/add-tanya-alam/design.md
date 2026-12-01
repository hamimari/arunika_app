## Context
Source documents: PRD and RFC "Tanya Alam" (Nov 17, 2026). Base branch for all three repos: `cart`. This change depends on `update-backoffice-roles` (migration V71); its own migration is V72. The RFC assumes a schema that differs from the repo:

| RFC assumption | Repo reality on `cart` |
| --- | --- |
| `/v1/...` app routes, "active child header" | unversioned routes; child-scoped data under `/children/:childId/...` (growth, huruf, angka), child ownership checked against the parent JWT |
| `parent_gate_at` on the session (server) | no server gate; `ParentalGateGuard` + `parental_gate_session.dart` on the device |
| Kartu Koleksi `organisms` | `ar_cards` (text id) |
| `owned_cards` | `user_entitlements(user_id, product_id)` via `product_ar_cards`, plus `ar_cards.is_free`; per parent account |
| `owned_cards.finder_badge_at` | new `child_card_finds(child_id, ar_card_id, found_at)` |
| `child_badges` for Tanya Alam | legacy `badges` / `user_badges` (V9, V10, tracing and counting, per parent user) are **removed** and replaced by a new generic `badges` + `child_badges` |
| template counter (implicit) | `nature_template_counts(provider, taxon_key, group_code, count, last_seen_at)` |
| Premium entitlement check | `EntitlementService.HasActiveSubscription(userID)` |
| push service | `NotificationService.SendToUser` (FCM), used by the parent-view follow-up |
| object storage with signed upload | `storage.Store` has `Put` / `URL` only (Local and R2 via aws-sdk-go-v2 s3); presign, get, delete and copy must be added |
| roles `nature_writer`, `nature_reviewer`, `admin` | `reviewer`, `approver`, `admin` from `update-backoffice-roles` |
| recorded narration + server TTS for templates | audio clips made by staff, entered as URLs in the backoffice; no TTS in the system |
| free 3/day, Premium 30/day | paid only, no trial; terms and `TANYA_ALAM` consent at purchase |
| `lib/features/tanya_alam/` | `lib/data/{api,models,repositories}`, `lib/core/<feature>`, `lib/presentation/screens/<feature>` |
| app has camera, ML Kit, sqflite | none of these packages are in `pubspec.yaml` yet |

## Goals / Non-Goals
- Goals: spoken answer within 5 s (p90, 4G); zero dangerous species shown as safe on the evaluation set; no generated text ever reaches a child; no face photo ever leaves the phone; cost ≤ €0,01 per photo; reuse auth, entitlements, storage, feature flags and the parental gate.
- Non-goals: the parent view (follow-up change), PRD FUTURE items, BioCLIP self-hosting, GPS, sharing, mushroom edibility, pet breeds.

## Decisions

### 1. Providers: Pl@ntNet for plants, self-hosted BioCLIP 2 for everything else
Pl@ntNet is a **plant-only** engine. Animals and insects go to **BioCLIP 2**, which we host ourselves. Paid specialist services (Kindwise insect.id, a general vision model) come later if usage grows; each is one more adapter behind `Provider` plus a route change in settings.

**Pl@ntNet licence** (my.plantnet.org, checked 1 Dec 2026):
- **Free plan:** 500 identifications a day, and commercial use is allowed within that limit. One free account per legal entity. Free use credits Pl@ntNet.
- **Pro plan:** €1.000 a year including 200k identifications, then €5 per 1.000. Commercial use above 500 a day requires Pro. The terms set no restriction on subscription apps.
- **Privacy:** photos are not stored and are processed in Europe.

**BioCLIP 2:**
- **Licence:** the model is MIT-licensed (weights on Hugging Face `imageomics/bioclip-2`, ViT-L/14). It is trained on TreeOfLife-200M.
- **Closed-world use:** it classifies zero-shot against a list of names we give it. We give it only the `live` species of the library (scientific + common names), plus one prompt per group (`a photo of a snake`, `a photo of a bird`, …). So it can only answer with species we have reviewed content for. Anything else lands at group level and gets the group template with its strict safety. This is the RFC's D9 idea, moved earlier and used for non-plants.
- **Privacy:** photos never leave our servers.
- **Service:** a small Python service, `nature-clip` (FastAPI + onnxruntime, CPU, model loaded once), in `arunika-backend/services/nature-clip/` with its own Dockerfile, added to `docker-compose` and the VPS deploy. It exposes `POST /classify {image, labels_version}` and `POST /labels` to rebuild the label set.
  - **Label embeddings:** text embeddings for the label set are computed when a species goes live and cached; each photo costs one image encode. The Go adapter `bioclip` calls it on the internal network.
- **Fitting the VPS (2 vCPU, 8 GB RAM):** the VPS already runs Postgres, Redis, the Go API and the backoffice (about 2 GB). RAM is not the limit; the 2 CPUs are. BioCLIP 2 (ViT-L/14) in fp32 on PyTorch is estimated at 3-5 s per photo, over the provider timeout. So `nature-clip` runs the model exported to **ONNX with int8 weights** on `onnxruntime` (estimated 1.5-3 s). The container is capped at 2 GB (`mem_limit`) and `cpus: 1.5`, and handles one photo at a time so it can never starve Postgres or the Go API. If BioCLIP 2 int8 does not fit, is too slow or loses too much accuracy, the fallback is **BioCLIP v1 (ViT-B/16, MIT)**, a much smaller model. The evaluation (task 8.1) picks between them using RAM, p90 latency and accuracy. If neither meets the 5 s budget, the options are more vCPUs or a separate small inference host.
- **Plant fallback:** BioCLIP is also the plant fallback when Pl@ntNet is down or the free tier guard (450/day) trips.

**Routes at launch:**

| Group | Primary | Fallback |
| --- | --- | --- |
| plant | Pl@ntNet | BioCLIP |
| insect | BioCLIP | (none) |
| animal | BioCLIP | (none) |
| unknown | BioCLIP | (none) |

When there is no answer, the group template is used.

The app shows "Identifikasi tumbuhan oleh Pl@ntNet" on Pl@ntNet results.

### 2. Pipeline (RFC order, unchanged)
1. Take the group hint and look up the route in `nature_settings.routes` (primary + fallback; a group with no provider goes straight to its template).
2. Call the primary with a 3,5 s timeout; on error or timeout call the fallback once; 5 s total budget.
3. Calibrate scores with the isotonic curve from `provider_calibrations` (identity curve until one is fitted).
4. Map taxon keys (GBIF id, else scientific name) to `species`, walking up to genus or family when the species is missing.
5. Band: high when top ≥ `t_high` (0,7) and top − second ≥ 0,2; medium when top ≥ `t_low` (0,4); low otherwise.
6. Apply strictest safety: the most severe of the top candidate, any candidate ≥ 0,15, the top's look-alikes and the never-safe taxon rules (Serpentes, Fungi, Vespidae, Apidae, Araneae, hairy-caterpillar flag).
7. Log the call in `identifications`.

Severity order: `ok < care < no_touch < poison_eat`. Never-safe rules are enforced in code as well as in data, so a mis-typed entry cannot make a snake safe. They also apply to the on-device group hint: a `Snake`, `Spider` or `Mushroom` label forces the strict level even when no provider is called.

### 3. Content only from the library or templates; audio as URLs
`ResolveContent` returns:
- name and the fact set for the child's age (3–6 → `facts_young`, 7–9 → `facts_older`; a missing set falls back to the other), with the age taken from `children.date_of_birth`
- safety message, first-aid note and talk prompt
- **audio URLs**
- `content_source` (`curated` or `template`)

**Audio.**
- **Where clips come from:** staff produce the clips themselves, with their own TTS app or a recording, host them, and paste the URLs into the backoffice.
- **What needs a clip:** every species version (name, safety, each fact) and every group template (safety, facts).
- **Checking a URL:** the backend accepts only `https` URLs that answer a HEAD request with 200 and an `audio/*` content type.
- **Stale clips:** a clip whose text changed after its URL was set is marked stale. Approval is refused while any clip is stale or missing.
- **No TTS in this system.**
- **Template and unknown names:** a template answer plays the group template clips. A species name not in the library is shown as text without audio. A clip that fails to load hides its play button.

Other rules: pets and farm animals are library entries at common-name level; only `live` versions are served; every template answer increments `nature_template_counts`.

### 4. Photo flow and storage
`POST /children/:childId/nature/uploads` returns a 10-minute presigned PUT URL for `nature/tmp/<uuid>.jpg` (R2), or a local upload endpoint in dev. `storage.Store` gains `PresignPut`, `Get`, `Delete` and `Copy`. Identify reads the object, runs the server face check when enabled, and sends bytes only to the provider. A worker deletes `nature/tmp/*` older than 24 h and nulls `photo_key`; an R2 lifecycle rule backs it up. Journal photos stay on the phone in this change, because cloud storage is a parent setting and comes in the follow-up.

### 5. Server-side face re-check
A `FaceDetector` interface runs before any provider. Pl@ntNet has no face flag, and the backend has no face model. `require_server_face_check` defaults to **off**, so the on-device check is the guard. Turning it on needs a detector, which can later run inside `nature-clip`. This is noted as a risk.

### 6. Quota and abuse caps
- **Daily quota:** `nature_quota(child_id, day)` is reserved with a conditional `UPDATE … used < $limit` (insert-on-conflict for the first photo), in the same transaction that logs the identification. The day is in Asia/Jakarta. The limit for buyers is 30 a day, from settings; there is no free tier. A group-template answer with no provider call still counts, because the child got an answer.
- **Refund:** the reservation is undone when every provider fails.
- **Abuse caps:** a Redis sliding window allows 60 calls a day per account and per `X-Device-Id`, then returns 429. The app adds `X-Device-Id` (a random UUID in secure storage) to Tanya Alam calls, because it sends no device id today.
- **Pl@ntNet free tier:** the adapter counts calls per UTC day. Above 450, plant photos go to the fallback route, or to the plant group template if no fallback is set, until `plantnet_plan = pro`.

### 7. Badges: legacy removed, new generic system
**Legacy removed:**
- the `badges` and `user_badges` tables (V9, V10, keyed to the parent `user_id`)
- `BadgeService.CheckAndAward` calls in `tracing_service.go` and `counting_service.go`
- `GET /badges`, the `/admin/content/badges` CRUD and the backoffice `BadgesPage.tsx`
- `models/children_badges.go`, a model with no table
- the `UserBadge` entry in account deletion

The app does not call `/badges`, so no app change is needed for the removal. The V72 migration drops both tables.

**New system:**
- `badges(id, code UNIQUE, feature, title, description, image_url, rule JSONB, sort, active, created_at, updated_at)`
- `child_badges(child_id FK children, badge_id FK badges, earned_at, PK(child_id, badge_id))`
- A rule is a typed JSON object evaluated by `BadgeService.Evaluate(tx, childID, feature)`. The first rule type is `nature_group_count` (`{group, count}`), plus `nature_card_finds` (`{count}`) for Kartu Nyata.
- Badges are managed on the backoffice Lencana page (reviewers edit, approvers activate) and seeded with Serangga 10, Bunga 5, Burung 5 and Kartu Nyata 3.
- Other features (Huruf, Angka) can add rule types later. No rule types exist for them in this change.

### 8. Journal and rewards in one transaction
`POST /children/:childId/nature/journal` is idempotent on a client UUID. In one transaction it:
1. upserts the entry on `(child_id, species_id)`
2. recomputes the explorer level (thresholds 1/10/20/30/50 from settings)
3. runs `BadgeService.Evaluate`
4. advances this week's missions (rule JSON `{group, colour_tag, trait, count}`)
5. checks Kartu Koleksi: if `species.ar_card_id` is set and the account owns the card (entitlement or free), it inserts `child_card_finds` if missing and returns the related Discovery. If the card is not owned, it returns the card name only, with no price.

Response: `{entry, level_up, new_badges[], mission_updates[], card_match}`. Mission claim is a separate call.

### 9. Paid feature; terms and consent at purchase
Tanya Alam is **paid only, with no free trial**. Only accounts with an active Tanya Alam entitlement can upload or identify (`402 PURCHASE_REQUIRED` otherwise). Prices are placeholders "[harga]".

**Product model (decided): a monthly subscription, also included in Akses Premium.**
- **Standalone:** a new premium package with type `feature_subscription`, feature `tanya_alam`, `duration_days` 30, bought through Google Play Billing like Akses Premium.
- **Why not `user_subscriptions`:** that table holds one row per user and means blanket Akses Premium. Reusing it would give a Tanya Alam buyer every Kartu AR and Dongeng, and a Tanya Alam renewal would overwrite a Premium row. So a new table `feature_subscriptions(user_id, feature, package_id, status, expires_at, auto_renew, provider)` with UNIQUE (user_id, feature) holds it, and `user_subscriptions` is not touched.
- **Premium covers it:** `EntitlementService.HasFeatureAccess(user, "tanya_alam")` is true when the feature subscription is active OR `HasActiveSubscription` (Akses Premium) is true. Upload and identify use this one check.
- **Play events:** `grantForPackage` gets a `feature_subscription` case that upserts the feature row and does NOT clear the cart. Renewal, recovery, restart, cancel (auto-renew off), revoke and refund notifications branch on the package type and update the feature row instead of `user_subscriptions`.
- **Not in the cart:** the cart is for single Kartu AR and Dongeng products; a subscription is bought from the Tanya Alam purchase screen.
- **Premium subscribers:** they never saw the Tanya Alam terms, so the first time they open Tanya Alam (behind the parental gate) they see the terms with the checkbox, no price and no purchase button. Accepting writes the `TANYA_ALAM` consent. If Premium lapses, access ends; the consent row stays.

The Kebijakan Privasi and the existing consent of other users are **not** touched. Consent is part of buying:
- **Where:** the Tanya Alam purchase screen, behind the existing parental gate.
- **What the parent sees:** the Tanya Alam terms (what is sent where: plants to Pl@ntNet in Europe, not stored; other photos processed on arunika's servers; uploads deleted within 24 h; no location; answers can be wrong and are not safety advice), with a required, unticked checkbox.
- **On purchase:** a `user_consents` row with document `TANYA_ALAM` and the terms version (the V60 CHECK is widened) is written before the Play purchase starts.
- **When the terms change:** if the terms version is raised, only Tanya Alam buyers are asked again, the next time they open Tanya Alam.
- **Backend enforcement:** upload and identify require both `HasFeatureAccess` and the current `TANYA_ALAM` consent.

The entry points (Belajar card, Beranda card) stay visible to non-buyers and open a locked preview. The child sees "Minta Ayah atau Ibu"; the purchase screen is only reachable behind the gate. No offer is ever shown on a child screen.

### 10. Retention and account deletion
- Temp photos are deleted after 24 h.
- `identifications.candidates` is reduced to the chosen species after 90 days.
- Account deletion (`account_deletion_service.go`) covers every new table.
- Per-find and delete-all for parents come with the parent-view follow-up.

### 11. Backoffice
- **Species workflow:** status goes `draft → in_review → live`. Each save creates a `species_versions` row. A `reviewer` writes and submits. Only an `approver` or `admin` approves, which sets `reviewed_by/at` and `current_version_id` and makes the species `live`. Every change is written to the existing admin audit log.
- **Writing queue:** `nature_template_counts` sorted with `never_safe` groups first, then by count. "Kurasi" creates a draft from a row.
- **Quality page:** aggregates from `identifications`.
- **Settings:** routes, thresholds, limits, prices, `plantnet_plan`, cost alert, missions and the kill switch.
- **Evaluation:** upload a CSV of labelled image URLs and run it in the background against chosen providers. Metrics: correct at species and common-name level, band mix, calibration error and **dangerous missed**, compared with the last run. A fitted curve can be saved to `provider_calibrations`.

### 12. App architecture
- **Flags:** `tanya_alam` from `app_feature_flags` (fail-closed) and `GET …/nature/config.enabled` (kill switch).
- **Capture:** the `camera` package, a full-screen preview with framing guide, a 72 px shutter and a spoken hint (a bundled clip). After capture, in an isolate:
  1. blur check (variance of Laplacian on a 256 px copy) and darkness check (mean < 40)
  2. ML Kit face detection: any face ≥ 4 % of the image deletes the file, writes a refused record and plays the spoken message
  3. ML Kit image labelling for "is it nature" and the group hint
  4. resize to 1024 px on the long side, JPEG 80, EXIF stripped
  Gallery pick is off in this change; the parent setting comes in the follow-up.
- **`CaptureCubit`:** aim → checking → uploading → identifying → result | pick | retake | refused | queued (offline).
- **Offline:** `sqflite` holds the upload queue and the journal (client UUID), and syncs when online.
- **Result screen:** photo, name, group tag, play button, one fact at a time, safety badge, source line, "Simpan ke Jurnal", "Bukan ini?" and the Pl@ntNet credit on plant results. For danger levels, the banner comes first and is read first; "Panggil Ayah atau Ibu" plays a bundled call sound, always on in this change; the first-aid card sits below. No percentages are shown.
- **Audio:** `just_audio` plays the URLs from the answer, prefetching the name and safety clips.
- **Routes:** `/tanya-alam` (Jurnal Alam), `/tanya-alam/kamera`, `/tanya-alam/hasil/:id`, and the consent sheet behind `ParentalGateGuard`.
- **Entry points:** a Belajar hub card, a Beranda featured card under the banner and the latest find in "Lanjutkan belajar".
- **Theme:** tint `#E6F2D8` and ink `#3F7A1F`.

## Risks / Trade-offs
- **Dangerous animal shown as safe:** mitigated by the strictest-candidate rule, never-safe rules in code (including on-device hint labels and BioCLIP group prompts), the zero-miss gate on the evaluation set and approver sign-off. BioCLIP only answers inside the library, so an unknown animal gets its group template.
- **BioCLIP accuracy and speed are unproven on our photos:** the evaluation set decides; the fallback plan is Kindwise insect.id for insects, a smaller model or a GPU host.
- **Operating our own model:** a new service to deploy and watch (memory, restarts). If it is down, non-plant photos get group templates and the quota is refunded.
- **No server face check:** a modified app could upload a face. Non-plant photos stay on our servers, and the temp object is deleted within 24 h. Running a face detector in `nature-clip` closes the gap later.
- **Audio URLs hosted elsewhere can break:** checked on save; the app hides the play button on load errors.
- **No free trial lowers discovery:** the locked preview card and the purchase screen must explain the feature well; usage metrics come only from buyers.
- **Pl@ntNet free tier is 500 a day per legal entity:** the guard stops at 450; sign Pro before the beta passes that.
- **Audio URLs can break:** the backoffice validates with a HEAD request on save, and the app hides the play button on load errors.
- **APK size (ML Kit, camera):** use the Play-services ML Kit variants and measure against the `apk-size-optimization` budget.
- **Removing legacy badges:** the tracing and counting award code goes away. The app does not show those badges, so users see no change.

## Migration Plan
1. `update-backoffice-roles` (V71) lands first.
2. `V72__tanya_alam_and_badges.sql` contains:
   - drop `user_badges` and `badges`; create the new `badges` and `child_badges`
   - the Tanya Alam enums and tables
   - the `tanya_alam` flag (off)
   - default `nature_settings`: routes as in §1, thresholds 0,7/0,4, limits 3/30/60, levels, `plantnet_plan = free`, `cost_alert_eur`, `enabled = true`, `require_server_face_check = false`
   - `group_templates` seed with the strictest safety for never-safe groups
   - the badge seed
3. Deploy the backend and `nature-clip`; create the Tanya Alam store product. Staff write the first 100 species with audio URLs (danger groups first) and the evaluation set.
4. Run the evaluation, fit calibration and confirm dangerous missed = 0.
5. Ship `add-tanya-alam-parent-view`.
6. Release the app with the flag off → staff → closed beta of 200 families → everyone.

Rollback: turning the flag off hides every entry point; `enabled = false` pauses the feature. The new tables are additive. The badge drop is one-way, but nothing reads the old badges.

## Open Questions
1. Decided: monthly subscription, also included in Akses Premium (design §9). Still open: the price ("[harga]") and the Play product id.
2. None for BioCLIP: the model size is decided by the evaluation (BioCLIP 2 int8 first, BioCLIP v1 as fallback).
3. Who approves species entries? (A role assignment in the backoffice.)
