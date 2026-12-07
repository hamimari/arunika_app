# API contract — Peta Petualangan

Single source of truth for backend, app and backoffice. Every route below gets a row in `arunika-backend/openapi.yaml` (copied to `arunika_app/test/contract/openapi.yaml` and `arunika-backoffice/src/test/contract/openapi.yaml`). Field names are exact.

## Conventions
- Base: same host as today, **no `/v1`**. JSON bodies, `Content-Type: application/json` unless noted.
- Success: `{"data": …}`. Error: `{"error": "<english message>", "code": "<CODE>", …extra}`. 204 has no body.
- Auth: app routes need `Authorization: Bearer <access JWT>` (`JWTAuthMiddleware`). Admin routes need the admin JWT (`AdminAuthMiddleware`).
- **Gate** = header `X-Parent-Gate: <gate_token>` (D-GATE), checked by `RequireParentGate`; failure → 403 `PARENT_GATE_REQUIRED`.
- **Flag**: every `/pp/*` route is wrapped by `RequireFlag("peta_petualangan")` (403 `FEATURE_DISABLED`); routes marked **S** also need `pp_sharing`. Flag values cached ≤ 30 s.
- Ids: UUID strings (lowercase, canonical). Client-minted ids (`map`, `hunt`, `clue`, `play`) must be UUID v4.
- Times: RFC 3339 UTC (`2026-12-07T09:30:00Z`).
- Unknown JSON fields → 400 `BAD_REQUEST` (decoder `DisallowUnknownFields`). Malformed JSON → 400 `BAD_REQUEST`.
- Another account's resource → **404** with the resource's not-found code, never 403.
- `If-Match` carries a bare integer revision (`If-Match: 23`); missing → 428 `IF_MATCH_REQUIRED`.

### Common error codes
| HTTP | code | Meaning |
|---|---|---|
| 400 | `BAD_REQUEST` | malformed JSON, unknown field, wrong type, bad UUID |
| 401 | (existing) | missing/invalid JWT |
| 403 | `PARENT_GATE_REQUIRED` | gate header missing/invalid/expired/other user or session |
| 403 | `FEATURE_DISABLED` | flag off (`{"flag": "pp_sharing"}`) |
| 403 | `PREMIUM_REQUIRED` | `{"limit": "maps" \| "template" \| "idea"}` |
| 403 | `ROLE_REQUIRED` | admin lacks the feature role |
| 404 | `MAP_NOT_FOUND`, `HUNT_NOT_FOUND`, `CLUE_NOT_FOUND`, `PLAY_NOT_FOUND`, `SHARE_NOT_FOUND`, `MEMBER_NOT_FOUND`, `LINK_NOT_FOUND`, `CHILD_NOT_FOUND`, `RIDDLE_NOT_FOUND`, `TEMPLATE_NOT_FOUND`, `IDEA_NOT_FOUND`, `COMPONENT_NOT_FOUND`, `HOLD_NOT_FOUND`, `MEDIA_NOT_FOUND`, `CODE_INVALID` | |
| 409 | `ID_CONFLICT` | client id already used by another account |
| 409 | `REV_CONFLICT` | `If-Match` stale; body has `server` |
| 410 | `SHARE_ENDED` | share ended or revoked |
| 410 | `SHARE_PAUSED` | active share that cannot be played for now (hunt not ready, or a shared pin no longer safe) |
| 413 | `DOC_TOO_LARGE`, `BODY_TOO_LARGE` | |
| 422 | `VALIDATION_FAILED` | field rule broken: `{"field": "name", "reason": "too_long"}` |
| 422 | `DOC_INVALID` | `{"problems": [{"path": "layers[0].items[3].c", "code": "DOC_UNKNOWN_COMPONENT"}]}` (≤ 50 problems) |
| 422 | `HUNT_INVALID` | `{"problems": [Problem]}` |
| 428 | `IF_MATCH_REQUIRED` | |
| 429 | `RATE_LIMITED`, `GATE_LOCKED`, `CODE_LOCKED` | `{"retry_after_s": 3600}` and `Retry-After` header |
| 503 | `GATE_UNAVAILABLE`, `LIMITER_UNAVAILABLE` | Redis down on fail-closed routes |

### Shared shapes
```
Problem   {"code": "UNSAFE_NEAR", "position": 2 | null, "detail": "kompor" | null}
Warning   {"code": "TEXT_FLAGGED" | "PIN_NEEDS_MOVE", "position": 3, "reasons": ["PHONE"]}
Checklist {"reachable": bool, "no_unsafe_places": bool, "door_adult": bool, "treat_hidden": bool}
MapSummary {"id","name","template","layers":["dalam","luar"],"rev":int,"pack_version":int,
            "counts":{"dalam":int,"luar":int},"drawn_by":{"child":int,"parent":int},
            "hunts":{"draft":int,"ready":int,"needs_review":int},"updated_at"}
Map       MapSummary + {"doc": MapDoc, "child_id": uuid|null}
Clue (in) {"id","position","is_treasure","kind":"riddle","layer","x","y","riddle_id":uuid|null,"text":string|null}
Clue (out) Clue(in) + {"anchor_item":str|null,"room_id":str|null,"crosses_door":str|null,"needs_move":bool,
            "has_voice":bool,"voice_ms":int|null,"voice_version":int,"riddle_text":str|null,"riddle_audio_url":str|null}
Hunt      {"id","map_id","title","created_by":"parent"|"child","status":"draft"|"ready"|"needs_review"|"archived",
           "checklist":Checklist,"map_rev":int,"rev":int,"ready_at":time|null,"clues":[Clue(out)],"updated_at"}
HuntSummary Hunt without "clues" + {"clue_count":int,"layers_used":["dalam","luar"]}
Preview   {"title","from","clue_count","map_name","layers":["dalam","luar"]}
ShareOwner {"id","hunt_id","status":"pending_review"|"active"|"ended"|"revoked","paused":bool,"show_nickname":bool,"nickname":str|null,
            "code":"482913"|null,           // only in the response that created it
            "code_expires_at":time|null,"access_until":time|null,"open_holds":int,
            "members":[{"id","label","status":"requested"|"invited"|"approved"|"declined"|"left","plays":int,"requested_at"}],
            "created_at"}
ShareGuest {"share_id","member_id","status","paused":bool,"preview":Preview,"access_until":time|null}
```

## Rate limits (`UserRateLimit`, per user id unless noted; Redis)
| Route | Limit | On Redis error |
|---|---|---|
| `POST /parent-gate/challenge` | 20 / 10 min | fail closed 503 |
| `POST /parent-gate/verify` | 10 wrong / 15 min → lock 15 min | fail closed 503 |
| `POST /pp/maps`, `PUT /pp/maps/{id}` | 120 / min | open |
| `PUT /pp/hunts/{id}`, `POST …/ready` | 60 / min | open |
| `POST /pp/clues/{id}/voice` | 30 / hour | open |
| `GET /pp/clues/{id}/voice`, `GET /pp/shares/{id}/snapshot` | 120 / hour | open |
| `POST /pp/hunts/{id}/shares` | 10 / day | closed |
| `POST /pp/shares/{id}/code` | 10 / day | closed |
| `POST /pp/shares/lookup` | 10 **failed** / hour → lock 1 h; 3000 wrong codes / hour over all accounts; plus 30 / hour per IP (IPv6: per /64) | closed |
| `POST /pp/shares/join`, `/accept`, `/invites` | 30 / hour | closed |
| `POST …/members/{id}/approve|decline` | 60 / hour | open |
| plays (`POST …/plays`, progress, finish) | 300 / hour | open |
| `GET /pp/media/{token}` | 300 / hour per IP | open |
| `POST /admin/pp/packs` | 10 / hour per admin | open |

---

## Parent gate
### POST /parent-gate/challenge
Auth JWT · Gate no · Flag none.
Request: `{}`. 201 `{"data": {"challenge_id": uuid, "question": "14 × 6", "expires_at": time}}`. 429 `RATE_LIMITED`, `GATE_LOCKED`; 503 `GATE_UNAVAILABLE`.

### POST /parent-gate/verify
Request `{"challenge_id": uuid, "answer": int}`.
200 `{"data": {"gate_token": "<jwt>", "expires_at": time}}` (exp = now + 600 s).
422 `GATE_WRONG` `{"attempts_left": 0..2}`; 410 `GATE_CHALLENGE_EXPIRED` (unknown, expired, other user/session, 3 wrong); 429 `GATE_LOCKED`; 503 `GATE_UNAVAILABLE`.

---

## Library (app)
### GET /pp/packs/latest
JWT. 200 `{"data": {"version": 4, "url": "https://media…/packs/komponen/v4.zip", "sha256": "…64 hex", "size_bytes": 912345, "published_at": time}}`; 200 `{"data": null}` when no pack is published.

### GET /pp/templates
200 `{"data": [{"id","name","description","layers":["dalam","luar"],"premium":bool,"locked":bool,"age_min":int|null,"age_max":int|null}]}`. Only `live`. `locked` = premium and caller not Premium. Docs come in the pack (manifest `templates`).

### GET /pp/ideas
200 `{"data": [{"id","name","steps":[{"component_id","layer"}],"age_min","age_max","premium","locked"}]}` (`live` only).

### GET /pp/riddles?component_id={id}&age={2..12}
`component_id` required (`^[a-z][a-z0-9_]{1,31}$`), `age` optional. 200 `{"data": [{"id","component_id","text","age_min","age_max","audio_url"}]}`: up to 3 `live` riddles of that component whose age range contains `age` (all ages if omitted), ordered by id (stable). 422 `VALIDATION_FAILED`.

## Maps
### GET /pp/maps
200 `{"data": [MapSummary]}` (caller's, not deleted, newest first) + `{"deleted": [uuid]}` deleted within 30 days (so other phones remove them).

### POST /pp/maps
Request `{"id": uuid, "template_id": "rumah_halaman", "name": "Rumah hamiz", "child_id": uuid|null, "doc": MapDoc|null}`. `doc` null → server builds from the template (latest pack); non-null (offline-created map) → validated (D-DOC), `template` must match `template_id`.
201 `{"data": Map}`; 200 same body when `id` already exists for the caller (idempotent). 403 `PREMIUM_REQUIRED` (`maps`, `template`); 404 `TEMPLATE_NOT_FOUND`, `CHILD_NOT_FOUND`; 409 `ID_CONFLICT`; 413; 422 `VALIDATION_FAILED` (`name` 1–40), `DOC_INVALID`.

### GET /pp/maps/{id}
200 `{"data": Map}` with header `ETag: "23"`. 404 `MAP_NOT_FOUND`.

### PUT /pp/maps/{id}
Header `If-Match: <rev>`. Request `{"doc": MapDoc}` (≤ 64 KiB). Name/layers/pack_version columns are taken from the doc.
200 `{"data": {"rev": 24, "updated_at": time, "needs_review_hunts": [uuid]}}`.
409 `REV_CONFLICT` `{"server": {"rev": 25, "doc": MapDoc}}`; 404; 413 `DOC_TOO_LARGE`; 422 `DOC_INVALID`; 428.

### DELETE /pp/maps/{id}
**Gate.** Soft-deletes the map, hard-deletes its hunts, clues, shares (revoked first) and queues voice deletion. 204. 404.

### GET /pp/maps/{id}/hunts
200 `{"data": [HuntSummary]}`.

## Hunts
### POST /pp/maps/{id}/hunts
**Gate.** Request `{"id": uuid, "title": "Harta Karun di Rumah", "created_by": "parent"|"child"}`. 201 `{"data": Hunt}` (status `draft`, empty clues, `map_rev` = current), 200 idempotent. 404 `MAP_NOT_FOUND`; 409 `ID_CONFLICT`; 422 `VALIDATION_FAILED`.

### GET /pp/hunts/{id}
Owner. 200 `{"data": Hunt}`. 404 `HUNT_NOT_FOUND`.

### PUT /pp/hunts/{id}
**Gate.** `If-Match: <hunt rev>`. Body ≤ 32 KiB:
`{"title": str 1–40, "map_rev": int, "checklist": Checklist, "clues": [Clue(in)] (0–11)}`. Replaces the clue list: clues removed vs the stored list are deleted (their voices queued for deletion); voices stay attached to surviving clue ids. Status: `ready`/`needs_review` → `draft` whenever clues or `map_rev` change; checklist-only change keeps `ready` only if the new checklist is all true.
200 `{"data": {"hunt": Hunt, "problems": [Problem], "warnings": [Warning]}}` (validator `save` mode; problems do not block saving).
400 structural (bad UUID, > 11 clues); 404 `HUNT_NOT_FOUND`, `RIDDLE_NOT_FOUND`; 409 `REV_CONFLICT` `{"server": Hunt}`; 409 `MAP_REV_STALE` `{"map_rev": 25}` when `map_rev` ≠ current; 422 `VALIDATION_FAILED` (text > 200, kind ≠ riddle → also `KIND_NOT_AVAILABLE` problem); 428.

### POST /pp/hunts/{id}/ready
**Gate.** Request `{"rev": int, "map_rev": int}`. Runs validator in `ready` mode with the caller's current entitlement.
200 `{"data": Hunt}` (status `ready`, `ready_at`). 409 `REV_CONFLICT`, `MAP_REV_STALE`; 422 `HUNT_INVALID` `{"problems": [...]}`; 404.

### DELETE /pp/hunts/{id}
**Gate.** 204 (shares revoked, voices queued). 404.

## Voice clues
### POST /pp/clues/{id}/voice
**Gate.** `multipart/form-data`, field `file` (ADTS AAC), request ≤ 200 KiB. Clue must belong to a hunt of the caller.
200 `{"data": {"clue_id": uuid, "voice_ms": 8200, "voice_version": 3}}`. 404 `CLUE_NOT_FOUND`; 413 `BODY_TOO_LARGE`; 422 `VOICE_INVALID` `{"reason": "not_aac"|"too_long"|"too_short"|"too_large"}`; 429. Saving changes hunt status `ready` → `draft`.

### DELETE /pp/clues/{id}/voice
**Gate.** 204. 404.

### GET /pp/clues/{id}/voice
Owner, no gate (playback). 200 `{"data": {"url": "https://api…/pp/media/<token>", "expires_at": time}}`. 404 `CLUE_NOT_FOUND`, `MEDIA_NOT_FOUND`.

### GET /pp/media/{token}
**No JWT** (the token is the signature, 10 min). 200 `audio/aac` bytes, `Cache-Control: private, no-store`, `X-Content-Type-Options: nosniff`. 404 `MEDIA_NOT_FOUND` (bad, expired, wrong prefix, missing object; same response). Not flag-wrapped.

## Plays and trophies
### POST /pp/hunts/{id}/plays
Owner of the hunt. Request `{"id": uuid, "child_id": uuid|null, "started_at": time}`. Hunt must be `ready`. `started_at` clamped to `[now−36h, now+5min]`. 201 `{"data": {"id", "clue_count", "found": 0}}`; 200 idempotent. 404 `HUNT_NOT_FOUND`, `CHILD_NOT_FOUND`; 409 `HUNT_NOT_READY`, `ID_CONFLICT`.

### POST /pp/shares/{id}/plays
Approved guest of an active share. Same body/response. 404 `SHARE_NOT_FOUND`; 410 `SHARE_ENDED`, `SHARE_PAUSED` (delete any offline copy for both).

### POST /pp/plays/{id}/progress
Player. `{"found": int, "at": time}`; `found` never decreases (lower values ignored), ≤ `clue_count`. 200 `{"data": {"found": int}}`. 404 `PLAY_NOT_FOUND`.

### POST /pp/plays/{id}/finish
Player. `{"found": int (= clue_count), "finished_at": time, "duration_s": int 0–86400, "crossed_layers": bool}`. Idempotent (first finish wins). 200 `{"data": {"trophy": {"play_id","title","finished_at","number": 4}}}`. 404; 422 `VALIDATION_FAILED` (`found` ≠ clue_count).

### GET /pp/trophies
200 `{"data": [{"play_id","title","finished_at","child_id"}]}` (caller's finished plays, newest first, max 100).

## Sharing (all **S**)
### POST /pp/hunts/{id}/shares
**Gate.** Request `{"show_nickname": bool, "nickname": str 1–20 | null}` (null → first token of the first child's name; must pass the clue filter). Hunt must be `ready`.
201 `{"data": ShareOwner}` — `status: "active"` with `code` and `code_expires_at`, or `status: "pending_review"` with `open_holds > 0` and no code.
404 `HUNT_NOT_FOUND`; 409 `HUNT_NOT_READY`, `SHARE_LIMIT` (3 non-ended per hunt); 422 `LABEL_FLAGGED`, `VALIDATION_FAILED` (bidi control in `nickname`); 429 (10/day).
A share not reviewed within 7 days of creation is `ended` with `access_until: null`; the app offers to share again.

### GET /pp/shares
Owner list. 200 `{"data": [ShareOwner]}` (code always null here; non-ended first, then last 10 ended).

### GET /pp/shares/{id}
Owner. 200 `{"data": ShareOwner}`. 404.

### POST /pp/shares/{id}/code
**Gate.** New code; old one invalid immediately. 201 `{"data": {"code": "730264", "code_expires_at": time}}`. 404; 409 `SHARE_NOT_ACTIVE`; 429.

### POST /pp/shares/{id}/invites
**Gate.** `{"link_id": uuid}` (a link owned by the caller). 201 `{"data": {"member_id", "status": "invited"}}`. 404 `SHARE_NOT_FOUND`, `LINK_NOT_FOUND`; 409 `SHARE_NOT_ACTIVE`, `SHARE_FULL`, `ALREADY_MEMBER`.

### POST /pp/shares/{id}/members/{member_id}/approve · /decline
**Gate.** Owner. 200 `{"data": {"member_id", "status": "approved"|"declined"}}`. 404 `SHARE_NOT_FOUND`, `MEMBER_NOT_FOUND`; 409 `SHARE_FULL` (approve), `MEMBER_NOT_PENDING`.

### DELETE /pp/shares/{id}
**Gate.** Owner revoke. 204. 404.

### POST /pp/shares/lookup
**Gate.** `{"code": "^[0-9]{6}$"}`. 200 `{"data": {"lookup_token": "<jwt 5 min>", "preview": Preview}}`. 404 `CODE_INVALID` (every failure, counted); 422 `VALIDATION_FAILED` (not 6 digits, not counted); 429 `CODE_LOCKED`; 503 `LIMITER_UNAVAILABLE`.

### POST /pp/shares/join
**Gate.** `{"lookup_token": str, "family_label": str 1–30}` (filter-checked). 202 `{"data": ShareGuest}` (status `requested`; idempotent). 404 `CODE_INVALID` (token invalid/expired or share no longer joinable); 422 `LABEL_FLAGGED`, `VALIDATION_FAILED` (bidi control in `family_label`, also on accept).

### GET /pp/shares/received
200 `{"data": [ShareGuest]}` (requested, invited, approved; ended ones for 1 day with `status` and no preview content beyond title).

### POST /pp/shares/{id}/accept
**Gate.** Invited guest. `{"family_label": str 1–30}`. 200 `{"data": ShareGuest}` (approved). 404; 409 `SHARE_FULL`, `MEMBER_NOT_PENDING`; 410.

### POST /pp/shares/{id}/leave
Guest. 204. 404.

### GET /pp/shares/{id}/snapshot
Approved guest, share `active`, `now < access_until`. 200 `{"data": {"share_id", "access_until", "snapshot": Snapshot}}` where each clue with `has_voice` gets `voice_url` + `voice_expires_at` (10 min) and riddle clues get `riddle_audio_url`. 404 `SHARE_NOT_FOUND` (not a member / not approved); 410 `SHARE_ENDED`, `SHARE_PAUSED` (delete any offline copy for both).
Snapshot fields: see design.md D-SHARE (`schema`, `title`, `from`, `map{name,grid,pack,layers,doors}`, `clues[{id,position,is_treasure,layer,x,y,anchor_component,room_name,text,has_voice,voice_ms,crosses_door}]`, `clue_count`). Layers contain items/paths/labels/rooms without `by`; no `strokes`.

### GET /pp/family-links
200 `{"data": [{"id", "label", "created_at"}]}`.

### DELETE /pp/family-links/{id}
**Gate.** Removes both directions and cuts each family off from the other's shares: the removed guest becomes `declined`, the caller as guest becomes `left`. 204. 404 `LINK_NOT_FOUND`.

---

## Admin (`/admin/pp/*`, admin JWT)
Role column: C = `pp_content`, M = `pp_moderator`. Lists accept `?page=1&page_size=50` (max 200) and return `{"data": [...], "total": int}`.

| Method and path | Role | Request | Response / errors |
|---|---|---|---|
| GET /admin/me/feature-roles | any admin | — | `{"data": {"roles": ["pp_content"]}}` |
| PUT /admin/admins/{id}/feature-roles | `publisher` (core role) | `{"roles": ["pp_content","pp_moderator"]}` | 200 `{"data": {"id","roles"}}`; 404 `ADMIN_NOT_FOUND`; 422 unknown role |
| GET /admin/pp/components | C | `?grp=` | `[{"id","name","grp","app_tab","layer","w","h","is_path","unsafe","blocking","rotatable","connects","links_layer","visible","sort","svg_url":str|null,"svg_bytes","used_in_maps":int,"in_pack":int|null,"changed_since_pack":bool}]` |
| POST /admin/pp/components | C | component fields without svg (`id` required, immutable) | 201; 409 `COMPONENT_EXISTS`; 422 `VALIDATION_FAILED` |
| GET /admin/pp/components/{id} | C | — | component |
| PUT /admin/pp/components/{id} | C | all editable fields (`id` not editable) | 200 component; 422 (e.g. `is_path` with w/h ≠ 1) |
| POST /admin/pp/components/{id}/svg | C | multipart `file` (≤ 40 KiB; request ≤ 64 KiB) | 200 `{"svg_url","svg_bytes","svg_sha256"}`; 422 `SVG_INVALID` `{"reason": "doctype"|"element:script"|"attr:onload"|"href"|"too_large"|"no_viewbox"|"not_svg"|...}` |
| GET /admin/pp/components/{id}/unsafe-impact | C | — | `{"hunts": int, "maps": int}`: ready/needs_review hunts with a pin within radius 1 of an item of this component (as if unsafe) |
| GET /admin/pp/bases · POST /admin/pp/bases · POST /admin/pp/bases/{id}/svg | C | base fields; svg ≤ 80 KiB | as components |
| GET /admin/pp/packs | C | — | `[{"version","size_bytes","sha256","published_at","published_by_email"}]` |
| POST /admin/pp/packs/validate | C | `{}` | 200 `{"ok": bool, "errors": [{"component_id","reason"}], "size_bytes": int, "unsafe_turned_on": [{"component_id","hunts":int}]}` (dry run) |
| POST /admin/pp/packs | C | `{"confirm_unsafe_changes": bool}` | 201 `{"version","url","sha256","size_bytes","hunts_marked_needs_review": int}`; 409 `PACK_UNCHANGED`; 422 `PACK_INVALID` `{"errors": [...]}`; 422 `CONFIRM_REQUIRED` when unsafe flags turned on and confirm is false |
| GET /admin/pp/riddles | C | `?component_id=&status=&age=` | `[{"id","component_id","component_name","text","age_min","age_max","voice_asset_id","voice_url","status","used_in_hunts"}]` |
| POST /admin/pp/riddles | C | `{"component_id","text","age_min","age_max","voice_asset_id":uuid|null,"status"}` | 201; 422 `RIDDLE_TEXT_FLAGGED` `{"reasons"}`, `VOICE_REQUIRED` (live without voice) |
| PUT /admin/pp/riddles/{id} | C | same | 200; same errors; 404 |
| GET/POST /admin/pp/templates, PUT /admin/pp/templates/{id} | C | `{"id","name","description","layers","doc","premium","age_min","age_max","status","sort"}` | `doc` validated with D-DOC (422 `DOC_INVALID`); templates reach apps with the next pack |
| GET/POST /admin/pp/ideas, PUT /admin/pp/ideas/{id} | C | `{"name","steps":[{"component_id","layer"}] (3–11, last = treasure step),"age_min","age_max","premium","status"}` | 422 unknown component |
| GET /admin/pp/stats | C or M | `?days=7` (1–90) | `{"codes_created","families_joined","requests_declined_pct","holds_auto","holds_open","maps_started","maps_with_hunt","hunts_ready","hunts_both_layers_pct","plays_started","plays_finished","median_play_minutes","playdate_codes_played_pct"}` (counts only) |
| GET /admin/pp/holds | M | `?status=open` | `[{"id","share_id","hunt_title","field","reasons","created_at","status"}]` (oldest first) |
| GET /admin/pp/holds/{id} | M | — | `{"id","field","reasons","text":str|null,"voice_url":str|null (admin media token 10 min),"context":{"position","layer","room_name"}}`; audited read |
| GET /admin/pp/media/{token} | M (token minted for that admin) | — | audio bytes |
| POST /admin/pp/holds/{id}/decide | M | `{"decision": "allow"|"hide"}` | 200 `{"id","status","share_status"}`; 409 `HOLD_DECIDED`; 404 |

Backoffice SVG preview: `GET` the public `svg_url` as a blob and show it with `<img src={blobUrl}>` (never inline).

## Push notifications (data keys; `link_type` = `pp`)
| type | to | Title / body (id-ID) | data |
|---|---|---|---|
| `pp_join_request` | owner | "Permintaan main bareng" / "{family_label} ingin memainkan {title}." | `{"link_type":"pp","target":"share","link_id":share_id}` |
| `pp_join_decided` | guest | "Main bareng disetujui" or "…belum disetujui" | `{"link_type":"pp","target":"received","link_id":share_id}` |
| `pp_invite` | guest | "Ada perburuan dari teman" | `{"link_type":"pp","target":"received","link_id":share_id}` |
| `pp_share_ready` | owner | "Perburuan siap dibagikan" | `{"link_type":"pp","target":"share","link_id":share_id}` |
| `pp_hold_hidden` | owner | "Satu petunjuk tidak dikirim" | `{"link_type":"pp","target":"share","link_id":share_id}` |
| `pp_hunt_needs_review` | owner | "Pindahkan titik perburuan" | `{"link_type":"pp","target":"hunt","link_id":hunt_id}` |
| (topic `pp_pack`, data-only) | all | — | `{"link_type":"pp","target":"pack","version":"5"}` |
Push bodies never contain clue text, codes or child names (family labels are chosen by the other parent and filter-checked). The stored inbox row of `pp_join_request` reads "Ada keluarga yang ingin memainkan {title}.": a family label is pushed but never stored.
