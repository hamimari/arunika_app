## ADDED Requirements

### Requirement: Signed photo upload
`POST /children/:childId/nature/uploads` SHALL return a presigned PUT URL valid for 10 minutes and an `upload_key` under `nature/tmp/`. The caller SHALL be the parent account that owns the child; otherwise the API SHALL respond 404.

#### Scenario: Upload URL for own child
- **WHEN** a parent requests an upload URL for their own child
- **THEN** the response SHALL contain a PUT URL that expires in 10 minutes and an `upload_key` starting with `nature/tmp/`

#### Scenario: Another family's child
- **WHEN** a parent requests an upload URL for a child of another account
- **THEN** the response SHALL be 404

### Requirement: Recognition routed by group with one fallback
`POST /children/:childId/nature/identify` with `{upload_key, group_hint, hint_labels, session_seconds}` SHALL route the photo by group using `nature_settings.routes`, which names an optional primary and fallback provider per group. The default routes SHALL send plants to Pl@ntNet with BioCLIP 2 as fallback, and insects, animals and unknown to BioCLIP 2 with no fallback. A group whose route has no available provider SHALL be answered with its group template.

#### Scenario: Plant goes to the plant service
- **WHEN** a photo is identified with `group_hint = plant`
- **THEN** the plant primary provider SHALL be called and the identification SHALL record it as `provider`

#### Scenario: Animal photo goes to BioCLIP
- **WHEN** a photo with `group_hint = animal` is identified
- **THEN** the BioCLIP provider SHALL be called

#### Scenario: BioCLIP service down
- **WHEN** the BioCLIP service is unreachable for an animal photo
- **THEN** the answer SHALL be the animal group template and the quota SHALL be refunded

#### Scenario: Primary fails, fallback answers
- **WHEN** the primary provider times out
- **THEN** the fallback SHALL be called once, `fallback_used` SHALL be true and the answer SHALL come from the fallback

#### Scenario: Every provider fails
- **WHEN** both primary and fallback fail
- **THEN** the response SHALL be 503 `PROVIDER_UNAVAILABLE` and the daily quota reservation SHALL be undone

### Requirement: Provider timeouts and data minimisation
Each provider call SHALL time out after 3,5 s; on error or timeout the fallback SHALL be called once; the total budget SHALL be 5 s. Providers SHALL receive the image bytes only, with no account, child or device identifier.

#### Scenario: No identifiers sent
- **WHEN** a provider is called
- **THEN** the request SHALL contain the image and provider credentials only

### Requirement: Pl@ntNet free-tier guard and credit
While `plantnet_plan = free`, the Pl@ntNet adapter SHALL count calls per UTC day and, above 450, SHALL route plant photos to the plant fallback or the plant group template. Plant answers from Pl@ntNet SHALL include a `credit` field naming Pl@ntNet.

#### Scenario: Free tier nearly used
- **WHEN** 450 Pl@ntNet calls were made today and the plan is free
- **THEN** the next plant photo SHALL NOT call Pl@ntNet

### Requirement: BioCLIP limited to the library
The BioCLIP provider SHALL classify only against labels built from `live` species (scientific and common names) and one prompt per group. The label set SHALL be rebuilt when a species goes live or is taken down. A best match that is a group prompt SHALL produce a group-level answer.

#### Scenario: Animal not in the library
- **WHEN** a child photographs an animal with no live species entry
- **THEN** the best BioCLIP label SHALL be a group prompt and the answer SHALL use that group's template

#### Scenario: New species goes live
- **WHEN** an approver makes a species live
- **THEN** the next BioCLIP call SHALL include that species in its labels

### Requirement: Calibrated confidence bands
Raw provider scores SHALL be mapped through the provider's calibration curve before banding. The band SHALL be `high` when the top score ≥ `t_high` (default 0,7) and leads the second by ≥ 0,2; `medium` when the top score ≥ `t_low` (default 0,4); otherwise `low`. Thresholds SHALL be per provider and editable in the backoffice. The response SHALL never include a numeric score.

#### Scenario: Two close answers
- **WHEN** calibrated scores are 0,72 and 0,61
- **THEN** the band SHALL be `medium` and up to 3 look-alike candidates SHALL be returned

#### Scenario: Low confidence
- **WHEN** the top calibrated score is 0,3
- **THEN** the band SHALL be `low` and no species card SHALL be returned

### Requirement: Results mapped to the species library
Provider taxa SHALL be matched to `species` by GBIF key, else scientific name. When the top species is not in the library, the answer SHALL use the closest library level (genus, then family) when one exists. Pets and farm animals SHALL be answered at common-name level only.

#### Scenario: Species missing, genus present
- **WHEN** the top candidate is a species not in the library but its genus is
- **THEN** the answer SHALL show the genus entry with `content_source = curated`

### Requirement: Strictest safety wins
The returned safety level SHALL be the most severe (`ok < care < no_touch < poison_eat`) of: the top candidate, any candidate with calibrated score ≥ 0,15, the top candidate's look-alikes, and any never-safe taxon rule matched (Serpentes, Fungi, Vespidae, Apidae, Araneae, hairy caterpillar). A never-safe match SHALL force at least `no_touch` (Fungi: `poison_eat`) regardless of library data. The API SHALL never describe an animal or plant as edible, harmless to touch, or a pet to catch.

#### Scenario: Unsure between a bee and a hover fly
- **WHEN** the top candidate is a hover fly (`ok`) and a bee scores 0,2
- **THEN** the safety level SHALL be `no_touch` with the bee's safety message

#### Scenario: Snake entry mis-typed as safe
- **WHEN** a Serpentes species entry has safety `ok`
- **THEN** the answer SHALL still be at least `no_touch`

#### Scenario: Any mushroom
- **WHEN** any candidate ≥ 0,15 belongs to Fungi
- **THEN** the safety level SHALL be `poison_eat`

### Requirement: Never-safe group hints
When no provider is called, a never-safe on-device label in `hint_labels` (snake, spider, mushroom) SHALL force the same strict safety level as a never-safe taxon.

#### Scenario: Snake label without provider
- **WHEN** `hint_labels` contains `snake` and the route has no provider
- **THEN** the answer safety SHALL be at least `no_touch`

### Requirement: Server-side face refusal
Before any provider call, the server SHALL run its face check on the uploaded image when `require_server_face_check` is on (default off until a detector is configured). A detected face SHALL delete the object, record a refused capture and respond with `band = refused` without using the quota.

#### Scenario: Modified app uploads a face
- **WHEN** an uploaded photo contains a face and the server check is on
- **THEN** no provider SHALL be called, the object SHALL be deleted and the response band SHALL be `refused`

### Requirement: Identification log
Every identify call SHALL write an `identifications` row with child, account, provider, fallback flag, candidates, band, species, content source, safety, cost in EUR and latency.

#### Scenario: Cost recorded
- **WHEN** an identification uses Kindwise insect.id
- **THEN** its row SHALL carry the unit cost from `nature_settings.prices`

### Requirement: Look-alike pick and wrong flag
`POST /children/:childId/nature/identify/:id/pick` SHALL store the child's chosen candidate (or "none") and `POST …/:id/wrong` SHALL set `wrong_flag`. Both SHALL be visible in the backoffice quality page.

#### Scenario: Child picks a look-alike
- **WHEN** the child picks the second candidate
- **THEN** `child_pick_id` SHALL be set and the response SHALL be the full answer for that species

### Requirement: Paid access only
Upload and identify SHALL respond 402 `PURCHASE_REQUIRED` unless the account has an active Tanya Alam subscription or an active Akses Premium subscription. There SHALL be no free photos and no trial.

#### Scenario: Premium subscriber identifies
- **WHEN** an account with active Akses Premium and a current `TANYA_ALAM` consent calls identify
- **THEN** the request SHALL be accepted without a separate Tanya Alam purchase

#### Scenario: Non-buyer identifies
- **WHEN** an account without the Tanya Alam entitlement calls identify
- **THEN** the response SHALL be 402 `PURCHASE_REQUIRED` and no provider SHALL be called

### Requirement: Daily quota per child
Each child of a buying account SHALL have a daily photo limit (default 30, from settings) reset at 00:00 Asia/Jakarta. The quota SHALL be reserved atomically for each answered identify call (provider or group template), and SHALL be undone when every provider fails. At the limit the API SHALL respond 429 `DAILY_LIMIT` without calling a provider.

#### Scenario: Limit reached
- **WHEN** a child with 30 photos used today identifies again
- **THEN** the response SHALL be 429 `DAILY_LIMIT`

#### Scenario: Parallel identifies at the edge
- **WHEN** 10 identify calls arrive in parallel with `used = limit − 1`
- **THEN** exactly one SHALL reserve the quota

### Requirement: Abuse caps, cost alert and kill switch
The API SHALL cap identify calls at 60 per day per account and per `X-Device-Id` (429 `RATE_LIMITED`). A daily job SHALL email admins when the day's cost passes `cost_alert_eur`. `nature_settings.enabled = false` SHALL make `GET …/nature/config` return `enabled: false` and identify return 503 `PAUSED`.

#### Scenario: Kill switch
- **WHEN** an admin sets `enabled` to false
- **THEN** config SHALL return `enabled: false` and identify SHALL return 503 `PAUSED`

### Requirement: Config endpoint
`GET /children/:childId/nature/config` SHALL return the enabled flag, whether the account has bought Tanya Alam, on-device thresholds (face area, blur, brightness, label confidence), the daily limit and today's remaining photos.

#### Scenario: Remaining photos
- **WHEN** a child of a buying account has used 1 photo today
- **THEN** config SHALL return `remaining_today = 29`
