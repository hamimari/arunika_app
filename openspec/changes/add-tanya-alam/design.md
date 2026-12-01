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
| recorded narration + server TTS for templates | recorded narration only; audio stored as URLs entered in the backoffice; no TTS |
| `lib/features/tanya_alam/` | `lib/data/{api,models,repositories}`, `lib/core/<feature>`, `lib/presentation/screens/<feature>` |
| app has camera, ML Kit, sqflite | none of these packages are in `pubspec.yaml` yet |

## Goals / Non-Goals
- Goals: spoken answer within 5 s (p90, 4G); zero dangerous species shown as safe on the evaluation set; no generated text ever reaches a child; no face photo ever leaves the phone; cost ≤ €0,01 per photo; reuse auth, entitlements, storage, feature flags and the parental gate.
- Non-goals: the parent view (follow-up change), PRD FUTURE items, BioCLIP self-hosting, GPS, sharing, mushroom edibility, pet breeds.

## Decisions

### 1. Providers: what Pl@ntNet covers and what it does not
Pl@ntNet is a **plant-only** engine (single-species identification, plus plant diseases and cultivated varieties). It does not recognise insects, birds, reptiles, mammals or fungi as animals. So the PRD's D2 uses three services: Pl@ntNet for plants, Kindwise insect.id for insects, and a general vision model for other animals.

Pl@ntNet licence (my.plantnet.org, checked 1 Dec 2026):
- **Free plan:** 500 identifications a day, and commercial use is allowed within that limit. One free account per legal entity. Free use should credit Pl@ntNet with the given sentence and logo.
- **Pro plan:** a signed contract, €1.000 a year including 200k identifications, then €5 per 1.000 (€4 per 1.000 above 3M). Commercial use above 500 a day requires Pro. The terms set no restriction on subscription apps.
- **Privacy:** photos are not stored; they live in memory only during identification. Hosted in Europe. Only the image is sent.
- So the PRD/RFC open question ("does Pro allow a subscription app?") is answered: yes, commercial use is the Pro plan's purpose.

The app shows "Identifikasi tumbuhan oleh Pl@ntNet" with the logo on plant results (free-plan credit; harmless on Pro).

**Animals and insects need a decision (open question 1).** The code is the same either way, because each service is an adapter behind `Provider` and routes are settings. Options:
- **A. Plants only at launch:** animal and insect photos get a group-level template answer. The group comes from on-device labels (bird, cat, insect, reptile…) with the group's strictest safety, e.g. every insect gets "Lihat dari jauh saja", every reptile and spider "Jangan disentuh!". There is no species name and no provider cost, and the journal still saves the group sticker.
- **B. A + Kindwise insect.id** (€0,01–0,05 per call) for insects, the riskiest group for children (caterpillars, wasps, bees).
- **C. B + a general vision model** for other animals at group / common-name level (vendor to choose; data terms for children's photos needed).
The plan builds the adapter interface, the Pl@ntNet adapter and option A's group fallback. Kindwise and vision adapters are built when chosen.

### 2. Pipeline (RFC order, unchanged)
1. Take the group hint and look up the route in `nature_settings.routes` (primary + fallback; a group with no provider goes straight to its template).
2. Call the primary with a 3,5 s timeout; on error or timeout call the fallback once; 5 s total budget.
3. Calibrate scores with the isotonic curve from `provider_calibrations` (identity curve until one is fitted).
4. Map taxon keys (GBIF id, else scientific name) to `species`, walking up to genus or family when the species is missing.
5. Band: high when top ≥ `t_high` (0,7) and top − second ≥ 0,2; medium when top ≥ `t_low` (0,4); low otherwise.
6. Apply strictest safety: the most severe of the top candidate, any candidate ≥ 0,15, the top's look-alikes and the never-safe taxon rules (Serpentes, Fungi, Vespidae, Apidae, Araneae, hairy-caterpillar flag).
7. Log the call in `identifications`.

Severity order: `ok < care < no_touch < poison_eat`. Never-safe rules are enforced in code as well as in data, so a mis-typed entry cannot make a snake safe. They also apply to the on-device group hint: a `Snake`, `Spider` or `Mushroom` label forces the strict level even when no provider is called.

### 3. Content only from the library or templates; voice from URLs
`ResolveContent` returns:
- name and the fact set for the child's age (3–6 → `facts_young`, 7–9 → `facts_older`; a missing set falls back to the other), with the age taken from `children.date_of_birth`
- safety message, first-aid note and talk prompt
- **audio URLs**
- `content_source` (`curated` or `template`)

Audio is recorded narration. In the backoffice each species version stores URLs (`audio.name`, `audio.safety`, `audio.facts_young[3]`, `audio.facts_older[3]`). Each group template stores URLs for its safety message and its two facts. The backoffice accepts URLs only, which are validated as `https` and audio content type by a HEAD request; no file upload. Staff host the files themselves, for example through the existing asset bucket.

A **template answer** plays the group template clips. A species name that is not in the library is shown as text without audio, using the provider common name if it passes the blocklist, else the group name. A clip with no URL hides its play button. Pets and farm animals are library entries at common-name level. Only `live` versions are served. Every template answer increments `nature_template_counts`.

### 4. Photo flow and storage
`POST /children/:childId/nature/uploads` returns a 10-minute presigned PUT URL for `nature/tmp/<uuid>.jpg` (R2), or a local upload endpoint in dev. `storage.Store` gains `PresignPut`, `Get`, `Delete` and `Copy`. Identify reads the object, runs the server face check when enabled, and sends bytes only to the provider. A worker deletes `nature/tmp/*` older than 24 h and nulls `photo_key`; an R2 lifecycle rule backs it up. Journal photos stay on the phone in this change, because cloud storage is a parent setting and comes in the follow-up.

### 5. Server-side face re-check
A `FaceDetector` interface runs before any provider. Pl@ntNet has no face flag, and the backend has no face model. `require_server_face_check` defaults to **off**, so the on-device check is the guard. Turning it on needs a detector, which ties to option C in §1. This is noted as a risk.

### 6. Quota and abuse caps
- **Daily quota:** `nature_quota(child_id, day)` is reserved with a conditional `UPDATE … used < $limit` (insert-on-conflict for the first photo), in the same transaction that logs the identification. The day is in Asia/Jakarta. The limit is 30 with an active subscription, else 3; both come from settings. A group-template answer with no provider call still counts, because the child got an answer.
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

### 9. Consent (stays in this change)
First use needs parental consent inside the existing gate, explaining what is sent and to whom (Pl@ntNet, Europe, photo not stored). It extends `user_consents` (V60): the migration widens the `document` CHECK to `NATURE_PHOTOS`. Upload and identify answer 403 `CONSENT_REQUIRED` until the current version is accepted. Consent is not part of the parent view, because the camera cannot be used without it.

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
- **Dangerous animal shown as safe:** mitigated by the strictest-candidate rule, never-safe rules in code (including on-device group hints), the zero-miss gate on the evaluation set and approver sign-off. With option A, no animal gets a species name, so the risk is limited to the group hint being wrong. A wrong hint falls back to the `unknown` template, which uses the strictest message.
- **Plants only at launch (option A) may feel thin for animal photos:** the group sticker and "arunika belum kenal hewan ini" keep the experience honest; adding B or C later is configuration plus one adapter.
- **No server face check:** a modified app could upload a face. Pl@ntNet does not store photos, and the temp object is deleted within 24 h. A detector closes the gap later.
- **Pl@ntNet free tier is 500 a day per legal entity:** the guard stops at 450; sign Pro before the beta passes that.
- **Audio URLs can break:** the backoffice validates with a HEAD request on save, and the app hides the play button on load errors.
- **APK size (ML Kit, camera):** use the Play-services ML Kit variants and measure against the `apk-size-optimization` budget.
- **Removing legacy badges:** the tracing and counting award code goes away. The app does not show those badges, so users see no change.

## Migration Plan
1. `update-backoffice-roles` (V71) lands first.
2. `V72__tanya_alam_and_badges.sql` contains:
   - drop `user_badges` and `badges`; create the new `badges` and `child_badges`
   - the Tanya Alam enums and tables
   - widen `user_consents.document` with `NATURE_PHOTOS`
   - the `tanya_alam` flag (off)
   - default `nature_settings`: routes with plants → Pl@ntNet and other groups → template, thresholds 0,7/0,4, limits 3/30/60, levels, `plantnet_plan = free`, `cost_alert_eur`, `enabled = true`, `require_server_face_check = false`
   - `group_templates` seed with the strictest safety for never-safe groups
   - the badge seed
3. Deploy the backend. Staff write the first 100 species with audio URLs (danger groups first) and the evaluation set.
4. Run the evaluation, fit calibration and confirm dangerous missed = 0.
5. Ship `add-tanya-alam-parent-view`.
6. Release the app with the flag off → staff → closed beta of 200 families → everyone.

Rollback: turning the flag off hides every entry point; `enabled = false` pauses the feature. The new tables are additive. The badge drop is one-way, but nothing reads the old badges.

## Open Questions
1. Animals and insects: option A (plants only + group templates), B (+ Kindwise insect.id) or C (+ a general vision model)? See §1.
2. Who approves species entries, and the fee per entry? (Now just a role assignment in the backoffice.)
