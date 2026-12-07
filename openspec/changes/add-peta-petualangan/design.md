# Design — Peta Petualangan

Read with `api-contract.md` (every route, field and error code) and `test-matrix.md` (every test). Where this file and the RFC differ, this file wins.

## Context
What exists on `feat/momen-tumbuh` (checked in code, Dec 2026):

- **Accounts and ids:** one parent account (`parents.id UUID`) owns `children(parent_id)`; child ids are UUID. JWT (`JWTAuthMiddleware`) sets `userID` (UUID string), `sid`, `jti`. No `/v1` prefix. Responses use `{"data": …}`; errors `{"error": "<msg>", "code": "<CODE>"}`. Child-scoped routes answer 404 for another account's child.
- **Parent gate:** client-only. `ParentalGateScreen` asks a×b (3–8), `ParentalGateSession.passed` is a static bool for the app session; the backend knows nothing about it. There is a server re-auth token (`POST /auth/reauth`, `X-Reauth-Token`, 5 min) for account deletion, signed with per-purpose keys in `services/purpose_token.go`.
- **Storage:** `storage.Store` has only `Put` and public `URL` (R2 behind a custom domain, or a local dir served at `/media/`). No private bucket, no signed URLs, no delete. `r2.dev` is blocked by Internet Positif.
- **Push:** `NotificationService.SendToUser(userID, type, PushMessage{Title, Body, Data})` (stores a `notifications` row, FCM to every token). No data-only (silent) push. App `PushLink.fromData` parses `link_type`.
- **Premium:** `EntitlementService.HasActiveSubscription(userID)`; the app reads `isSubscribed` from the cached profile.
- **Flags:** `app_feature_flags` rows; app `FeatureFlagsNotifier.failClosed`.
- **Admin:** `/admin/*` with `AdminAuthMiddleware`; one `admin_users.role` (`editor` | `publisher`) read per request by `RequireAdminRole`. Uploads: `POST /admin/assets` (PNG/WebP images, ADTS-AAC/MP3 audio ≤ 300 KB and ≤ 10 s) into `content_assets`. `AuditService.Record`.
- **Rate limits:** `RateLimitMiddleware` is per IP, fails open.
- **Account deletion:** `AccountDeletionService.DeleteAccount` deletes rows explicitly and anonymises `parents` (no cascade from `parents`).
- **Jurnal Alam:** does not exist here. It lives only on unmerged `origin/feat/tanya-alam` (`nature_journal_entries`, species-keyed), which has no sticker type.
- **App:** Belajar hub (`BelajarHubScreen`, `BelajarDestination`, `BelajarMenuKey`), screens pushed with `Navigator` inside the Belajar tab; Cubits; `sqflite`, `record` 7, `just_audio`, `cryptography`, `archive`, `connectivity_plus`, `flutter_secure_storage` present; **`flutter_svg` and any TTS are absent**. First child via `GrowthCubit.firstChildId()`.
- **Tests:** backend `tests/{db,api,contract,security,e2e}` with testcontainers (Postgres 15, Redis); Docker is available in this environment and `go test ./tests/db/ ./tests/api/ ./tests/contract/ ./tests/security/` ran green on this worktree. Golden files shared with the app are pinned by SHA-256 in both repos (WHO LMS precedent).
- **Migrations:** highest V78 on all local and remote branches. Next: **V79**.

## Goals / Non-Goals
- Goals: PRD phase 1 (every MUST and SHOULD of R1–R6, D1–D9, Limits, Privacy) on the existing stack; server-enforced safety (validator, gate, sharing, filter), identical Go/Dart validation, offline drawing and play.
- Non-Goals: phase 2 clue kinds, rooms resizing (R1.7), floors (R1.8), class codes (R5.9), true 3D, hunts on two maps, background sync, iOS release testing, a real speech-to-text vendor.

## RFC/PRD vs code: mismatches and resolutions
| # | RFC / PRD | Code reality | Resolution |
|---|---|---|---|
| M1 | `/v1/pp/*`, `/bo/v1/pp/*` | No `/v1`; admin is `/admin/*` | App routes `/pp/*`; admin `/admin/pp/*`. |
| M2 | `BIGINT` account ids, `TEXT` map ids, `BIGSERIAL` shares | `parents.id`, `children.id`, `admin_users.id` are UUID | All account/child/admin refs UUID with FKs. Maps, hunts, clues, plays are **client-minted UUID v4** (offline creation, idempotent create). Shares, members, holds, links are server UUIDs. Item/path/label/room/door ids inside the document are short strings. |
| M3 | Gate token "from the last 10 minutes" | Client-only math gate | New server gate (D-GATE). |
| M4 | Private bucket + signed upload URL for voice | Public store only | `storage.PrivateStore` (new private R2 bucket or local dir not served). Voice is **uploaded through the API** (validated before storing), downloaded through **API-signed media URLs** (`/pp/media/{token}`, 10 min). No presigned R2 URLs (avoids the R2 S3 endpoint domain and lets the server validate bytes). |
| M5 | Roles `pp_content`, `pp_moderator` | Single `role` column (`editor`/`publisher`); unmerged branch renames it to `admin`/`approver`/`reviewer` | Separate table `admin_feature_roles(admin_id, role)`; independent of the role column, so it survives the rename. Granted by a publisher (or `admin` after the rename). |
| M6 | Silent push on pack publish | No data-only push | Add `NotificationService.SendDataToTopic(topic, data)` (no `notification` block) to topic `pp_pack`; the app also checks `GET /pp/packs/latest` on app start (≤ once per 6 h) and when the hub opens. |
| M7 | Jurnal Alam `hunt_trophy` sticker | No Jurnal Alam on this base | Trophies are `pp_plays` rows with `finished_at` and a title snapshot, listed by `GET /pp/trophies` and shown on the hub ("Harta yang sudah ditemukan") and the treasure screen ("Masuk ke koleksi harta · harta ke-N"). A `TrophySink` interface in the app gets a Jurnal Alam implementation when Tanya Alam merges (gap G7). |
| M8 | Server-side Indonesian speech-to-text | No vendor | `Transcriber` interface, default `NoTranscriber` (returns `ErrTranscriberUnavailable`). Every recorded voice in a share is held (`VOICE_UNREVIEWED`) for a moderator to listen to. Fail closed. |
| M9 | `bloc/` with Blocs | App uses Cubits | Cubits; the play state machine is a pure class `PlayMachine` wrapped by `PlayCubit`. |
| M10 | GoRouter routes `/peta/...` | Belajar features are pushed inside the Belajar tab | `BelajarDestination.peta` opens `PpHubScreen`; other screens pushed with `MaterialPageRoute(settings: RouteSettings(name: 'pp-…'))`. No GoRouter routes. |
| M11 | Typed clue "read aloud"; spoken placement prompts (R2.2) | No TTS in the app | Add `flutter_tts` (on-device Android TTS, language `id-ID`, nothing leaves the phone). If no Indonesian voice is installed, text stays on screen and "Dengar" is hidden for typed clues (gap G9). |
| M12 | `GET /pp/shares/{id}/snapshot` via signed URL | — | Snapshot JSON served directly by the API to approved guests (auth checked per request); only voice files use signed media URLs. |
| M13 | Approve route uses `{acc}` (account id) | Exposing account UUIDs to other families is unnecessary | Members and links are addressed by their own opaque ids (`member_id`, `link_id`). |
| M14 | Code stored as "salted hash" | A per-row salt prevents indexed lookup | Keyed hash: `code_hash = hex(HMAC-SHA256(K_code, code))`, `K_code = HMAC-SHA256(JWT_SECRET, "arunika/pp-share-code")`; unique partial index. Stronger than a salt against offline guessing (key never in DB). |
| M15 | Unsafe flag change "job marks hunts `needs_review`" | — | Takes effect at **pack publish** (the server validator uses the latest published pack's manifest), so app and server judge with the same data. |
| M16 | `pp_components.app_tab` and design p01 (pagar in tab Jalur) vs p12 (pagar group Bangunan) | — | `app_tab` stays a separate editable column, defaulted from the group. |
| M17 | Backoffice design has no "blocking" toggle; RFC has `blocking` | — | Add toggle "Menghalangi (tidak bisa dijangkau)" to the component panel. |
| M18 | Riddle `voice_key` | `content_assets` already stores validated admin audio | `pp_riddles.voice_asset_id → content_assets(id)`, uploaded with the existing `POST /admin/assets` (kind `audio`). |
| M19 | `pp_clues.riddle_id BIGINT` | — | UUID FK to `pp_riddles`. |
| M20 | RFC "join" pushes the owner after code entry; PRD R5.5 "sees a preview, asks permission" | — | Two steps: `POST /pp/shares/lookup` (code → minimal preview + 5-min lookup token) and `POST /pp/shares/join` (token → request). Both count toward the attempt limit. |

## Decisions

### D-ARCH. Components
- Backend: new pure package `petualangan/` (no DB, no gin): `doc.go` (types + `ParseDoc`), `docvalidate.go`, `validate.go` (hunt `Validate`), `raster.go`, `filter.go`, `svgcheck.go`, `adts.go` (wraps the existing ADTS parsing, moved to `petualangan` and reused by `services/asset_inspect.go`), `sanitize.go` (snapshot), `testdata/`. Services `services/pp_*.go` own DB work; handlers `handlers/pp_handler.go`, `handlers/admin_pp_handler.go`, `handlers/parent_gate_handler.go`.
- App: `lib/features/peta_petualangan/{data,domain,render,bloc,ui}` (RFC layout, Cubits) and shared `lib/core/parent_gate/`.
- Backoffice: `src/api/pp.ts`, `src/pages/pp/`.

### D-GATE. Server parent gate
- `POST /parent-gate/challenge` creates a challenge: `a` uniform in [12, 29], `b` in [3, 9] (CSPRNG), question `"{a} × {b}"`. Stored in Redis `pgate:ch:{id}` = `{user_id, sid, answer_hmac, attempts:0}` TTL 120 s. Max 20 challenges per user per 10 min (429 `RATE_LIMITED`).
- `POST /parent-gate/verify {challenge_id, answer}`: challenge must belong to the caller (user and `sid`); compare `HMAC(answer)` in constant time. Wrong → attempts+1; 3 wrong on one challenge deletes it; 10 wrong per user per 15 min → `pgate:lock:{user}` for 15 min (429 `GATE_LOCKED`, `retry_after_s`). Right → delete challenge, return a purpose token (`signPurposeToken("parent_gate", …)`, HS256 with key derived as in `purpose_token.go`) with claims `uid`, `sid`, `jti`, `iat`, `exp = iat + 600 s`.
- `middlewares.RequireParentGate()` reads `X-Parent-Gate`; valid signature + purpose `parent_gate` + `uid == userID` + `sid == sid of the access token` + not expired → next; else 403 `PARENT_GATE_REQUIRED`. Not single-use (a parent does several gated steps in 10 minutes). Logout blacklists the access token, which kills the `sid` binding in practice (new login = new `sid`).
- Redis down: challenge/verify return 503 `GATE_UNAVAILABLE` (fail closed); verifying an existing token needs no Redis.
- App: `ServerParentGate.ensureToken(context)` returns a cached token if it has > 60 s left, else shows `ServerParentGateScreen` (same look as `ParentalGateScreen`, question from the server, numeric field). Tokens live in memory only. Any 403 `PARENT_GATE_REQUIRED` drops the cached token and re-asks once. Passing the server gate also sets `ParentalGateSession.passed = true`; the reverse is not true.
- Strength: a 2-digit × 1-digit product is an age gate, not authentication. It blocks a 3–8 year old and is now enforced server-side. Stronger options are a product decision (gap G3).

### D-DATA. Final SQL (`db/migrations/V79__create_peta_petualangan.sql`)
```sql
-- V79: Peta Petualangan — map documents, hunts and clues, plays, playdate shares,
-- component library and packs, riddles, templates, hunt ideas, moderation holds,
-- per-feature admin roles. Maps never hold photos, GPS or addresses.

DO $$ BEGIN
    CREATE TYPE pp_clue_kind AS ENUM ('riddle', 'kartu', 'alam');  -- kartu, alam: phase 2, rejected by the API in phase 1
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS admin_feature_roles (
    admin_id   UUID        NOT NULL REFERENCES admin_users(id) ON DELETE CASCADE,
    role       TEXT        NOT NULL CHECK (role IN ('pp_content', 'pp_moderator')),
    granted_by UUID        REFERENCES admin_users(id) ON DELETE SET NULL,
    granted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (admin_id, role)
);

-- ── Library ──────────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS pp_components (
    id          TEXT PRIMARY KEY CHECK (id ~ '^[a-z][a-z0-9_]{1,31}$'),
    name        TEXT        NOT NULL CHECK (char_length(name) BETWEEN 1 AND 40),
    grp         TEXT        NOT NULL CHECK (grp IN ('hiasan','alam','bangunan','bermain','jalur','perabot','mainan','ruang','penanda')),
    app_tab     TEXT        NOT NULL CHECK (app_tab IN ('stiker','gambar','jalur','penanda','perabot','mainan','ruangan')),
    layer       TEXT        NOT NULL CHECK (layer IN ('dalam','luar','keduanya')),
    w           SMALLINT    NOT NULL CHECK (w BETWEEN 1 AND 4),
    h           SMALLINT    NOT NULL CHECK (h BETWEEN 1 AND 4),
    is_path     BOOLEAN     NOT NULL DEFAULT FALSE,
    unsafe      BOOLEAN     NOT NULL DEFAULT FALSE,
    blocking    BOOLEAN     NOT NULL DEFAULT FALSE,
    rotatable   BOOLEAN     NOT NULL DEFAULT FALSE,
    connects    BOOLEAN     NOT NULL DEFAULT FALSE,
    links_layer BOOLEAN     NOT NULL DEFAULT FALSE,   -- house/school: tap opens the inside layer
    visible     BOOLEAN     NOT NULL DEFAULT TRUE,
    sort        SMALLINT    NOT NULL DEFAULT 0,
    svg_key     TEXT,                                  -- public store key pp/svg/{sha256}.svg
    svg_sha256  TEXT        CHECK (svg_sha256 ~ '^[0-9a-f]{64}$'),
    svg_bytes   INTEGER     CHECK (svg_bytes BETWEEN 1 AND 40960),
    updated_by  UUID        REFERENCES admin_users(id) ON DELETE SET NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (NOT (is_path AND (w <> 1 OR h <> 1)))
);

CREATE TABLE IF NOT EXISTS pp_bases (                  -- base art per layer (halaman_v2, denah_2kamar_v1)
    id          TEXT PRIMARY KEY CHECK (id ~ '^[a-z][a-z0-9_]{1,31}$'),
    name        TEXT        NOT NULL CHECK (char_length(name) BETWEEN 1 AND 40),
    kind        TEXT        NOT NULL CHECK (kind IN ('inside','outside')),
    svg_key     TEXT,
    svg_sha256  TEXT        CHECK (svg_sha256 ~ '^[0-9a-f]{64}$'),
    svg_bytes   INTEGER     CHECK (svg_bytes BETWEEN 1 AND 81920),
    updated_by  UUID        REFERENCES admin_users(id) ON DELETE SET NULL,
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS pp_packs (
    version      INTEGER PRIMARY KEY CHECK (version >= 1),
    manifest     JSONB       NOT NULL,
    zip_key      TEXT        NOT NULL,                 -- packs/komponen/v{n}.zip (public store)
    sha256       TEXT        NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
    size_bytes   INTEGER     NOT NULL CHECK (size_bytes BETWEEN 1 AND 3145728),
    published_by UUID        REFERENCES admin_users(id) ON DELETE SET NULL,
    published_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS pp_templates (
    id          TEXT PRIMARY KEY CHECK (id ~ '^[a-z][a-z0-9_]{1,31}$'),
    name        TEXT        NOT NULL CHECK (char_length(name) BETWEEN 1 AND 40),
    description TEXT        NOT NULL DEFAULT '' CHECK (char_length(description) <= 200),
    layers      TEXT[]      NOT NULL CHECK (layers <@ ARRAY['dalam','luar']::TEXT[] AND cardinality(layers) BETWEEN 1 AND 2),
    doc         JSONB       NOT NULL,                  -- a map document (schema 1) without map_id/rev
    premium     BOOLEAN     NOT NULL DEFAULT FALSE,
    age_min     SMALLINT    CHECK (age_min BETWEEN 2 AND 12),
    age_max     SMALLINT    CHECK (age_max BETWEEN 2 AND 12),
    status      TEXT        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','live','hidden')),
    sort        SMALLINT    NOT NULL DEFAULT 0,
    updated_by  UUID        REFERENCES admin_users(id) ON DELETE SET NULL,
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS pp_riddles (
    id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    component_id   TEXT        NOT NULL REFERENCES pp_components(id),
    text           TEXT        NOT NULL CHECK (char_length(text) BETWEEN 5 AND 200),
    age_min        SMALLINT    NOT NULL DEFAULT 3 CHECK (age_min BETWEEN 2 AND 12),
    age_max        SMALLINT    NOT NULL DEFAULT 8 CHECK (age_max BETWEEN 2 AND 12),
    voice_asset_id UUID        REFERENCES content_assets(id) ON DELETE SET NULL,
    status         TEXT        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','live','hidden')),
    updated_by     UUID        REFERENCES admin_users(id) ON DELETE SET NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (age_min <= age_max),
    CHECK (status <> 'live' OR voice_asset_id IS NOT NULL)        -- R6.6
);
CREATE INDEX IF NOT EXISTS pp_riddles_component_idx ON pp_riddles (component_id) WHERE status = 'live';

CREATE TABLE IF NOT EXISTS pp_hunt_ideas (
    id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name       TEXT        NOT NULL CHECK (char_length(name) BETWEEN 1 AND 40),
    steps      JSONB       NOT NULL,      -- [{"component_id":"kasur","layer":"dalam"}, …], 2–10 then treasure
    age_min    SMALLINT    NOT NULL DEFAULT 3,
    age_max    SMALLINT    NOT NULL DEFAULT 8,
    premium    BOOLEAN     NOT NULL DEFAULT FALSE,
    status     TEXT        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','live','hidden')),
    updated_by UUID        REFERENCES admin_users(id) ON DELETE SET NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ── Family data ──────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS pp_maps (
    id           UUID PRIMARY KEY,                    -- client-minted v4
    account_id   UUID        NOT NULL REFERENCES parents(id),
    child_id     UUID        REFERENCES children(id) ON DELETE SET NULL,
    name         TEXT        NOT NULL CHECK (char_length(name) BETWEEN 1 AND 40),
    template     TEXT        NOT NULL,
    layers       TEXT[]      NOT NULL,
    doc          JSONB       NOT NULL,
    rev          INTEGER     NOT NULL DEFAULT 1 CHECK (rev >= 1),
    pack_version INTEGER     NOT NULL DEFAULT 0,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at   TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS pp_maps_account_idx ON pp_maps (account_id) WHERE deleted_at IS NULL;

CREATE TABLE IF NOT EXISTS pp_hunts (
    id         UUID PRIMARY KEY,                      -- client-minted v4
    map_id     UUID        NOT NULL REFERENCES pp_maps(id) ON DELETE CASCADE,
    account_id UUID        NOT NULL REFERENCES parents(id),
    title      TEXT        NOT NULL CHECK (char_length(title) BETWEEN 1 AND 40),
    created_by TEXT        NOT NULL CHECK (created_by IN ('parent','child')),
    status     TEXT        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','ready','needs_review','archived')),
    checklist  JSONB       NOT NULL DEFAULT '{"reachable":false,"no_unsafe_places":false,"door_adult":false,"treat_hidden":false}',
    map_rev    INTEGER     NOT NULL,
    rev        INTEGER     NOT NULL DEFAULT 1,
    ready_at   TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS pp_hunts_map_idx ON pp_hunts (map_id);
CREATE INDEX IF NOT EXISTS pp_hunts_account_idx ON pp_hunts (account_id);

CREATE TABLE IF NOT EXISTS pp_clues (
    id               UUID PRIMARY KEY,                -- client-minted v4
    hunt_id          UUID        NOT NULL REFERENCES pp_hunts(id) ON DELETE CASCADE,
    position         SMALLINT    NOT NULL CHECK (position BETWEEN 1 AND 11),
    is_treasure      BOOLEAN     NOT NULL DEFAULT FALSE,
    kind             pp_clue_kind NOT NULL DEFAULT 'riddle',
    layer            TEXT        NOT NULL CHECK (layer IN ('dalam','luar')),
    x                SMALLINT    NOT NULL CHECK (x BETWEEN 0 AND 31),
    y                SMALLINT    NOT NULL CHECK (y BETWEEN 0 AND 31),
    anchor_item      TEXT,                            -- server-computed (D-VAL N1)
    room_id          TEXT,                            -- server-computed (D-VAL N2)
    riddle_id        UUID        REFERENCES pp_riddles(id) ON DELETE SET NULL,
    text             TEXT        CHECK (char_length(text) <= 200),
    voice_key        TEXT,                            -- private store key, server-generated
    voice_ms         INTEGER     CHECK (voice_ms BETWEEN 1 AND 30500),
    voice_version    INTEGER     NOT NULL DEFAULT 0,
    voice_transcript TEXT        CHECK (char_length(voice_transcript) <= 1000),
    crosses_door     TEXT,                            -- server-computed (D-VAL R6)
    needs_move       BOOLEAN     NOT NULL DEFAULT FALSE,   -- R6.8: pin now inside an unsafe radius
    UNIQUE (hunt_id, position) DEFERRABLE INITIALLY DEFERRED
);

CREATE TABLE IF NOT EXISTS pp_shares (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hunt_id         UUID        NOT NULL REFERENCES pp_hunts(id) ON DELETE CASCADE,
    owner_account   UUID        NOT NULL REFERENCES parents(id),
    status          TEXT        NOT NULL CHECK (status IN ('pending_review','active','ended','revoked')),
    code_hash       TEXT,
    code_expires_at TIMESTAMPTZ,
    max_families    SMALLINT    NOT NULL DEFAULT 5 CHECK (max_families BETWEEN 1 AND 5),
    show_nickname   BOOLEAN     NOT NULL DEFAULT TRUE,
    nickname        TEXT        CHECK (char_length(nickname) BETWEEN 1 AND 20),
    snapshot        JSONB       NOT NULL,
    activated_at    TIMESTAMPTZ,
    access_until    TIMESTAMPTZ,                      -- activated_at + 7 days
    revoked_at      TIMESTAMPTZ,
    ended_at        TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (status <> 'active' OR access_until IS NOT NULL)
);
CREATE UNIQUE INDEX IF NOT EXISTS pp_shares_code_idx ON pp_shares (code_hash) WHERE code_hash IS NOT NULL;
CREATE INDEX IF NOT EXISTS pp_shares_owner_idx ON pp_shares (owner_account);

CREATE TABLE IF NOT EXISTS pp_share_members (
    id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    share_id      UUID        NOT NULL REFERENCES pp_shares(id) ON DELETE CASCADE,
    guest_account UUID        NOT NULL REFERENCES parents(id),
    guest_label   TEXT        NOT NULL CHECK (char_length(guest_label) BETWEEN 1 AND 30),
    status        TEXT        NOT NULL CHECK (status IN ('requested','invited','approved','declined','left')),
    requested_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    decided_at    TIMESTAMPTZ,
    UNIQUE (share_id, guest_account)
);
CREATE INDEX IF NOT EXISTS pp_share_members_guest_idx ON pp_share_members (guest_account);

CREATE TABLE IF NOT EXISTS pp_share_voices (            -- share-owned voice copies, deleted at access end
    share_id  UUID NOT NULL REFERENCES pp_shares(id) ON DELETE CASCADE,
    clue_id   UUID NOT NULL,                          -- snapshot clue id
    voice_key TEXT NOT NULL,
    voice_ms  INTEGER NOT NULL,
    PRIMARY KEY (share_id, clue_id)
);

CREATE TABLE IF NOT EXISTS pp_family_links (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    account_id      UUID        NOT NULL REFERENCES parents(id),
    peer_account_id UUID        NOT NULL REFERENCES parents(id),
    peer_label      TEXT        NOT NULL CHECK (char_length(peer_label) BETWEEN 1 AND 30),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (account_id, peer_account_id),
    CHECK (account_id <> peer_account_id)
);

CREATE TABLE IF NOT EXISTS pp_clue_holds (
    id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    share_id   UUID        NOT NULL REFERENCES pp_shares(id) ON DELETE CASCADE,
    clue_id    UUID,                                  -- snapshot clue id; NULL for title/map-name holds
    field      TEXT        NOT NULL CHECK (field IN ('text','voice','title')),
    reasons    TEXT[]      NOT NULL,                  -- PHONE, ADDRESS, UNSAFE_PLACE, RUDE, VOICE_UNREVIEWED
    status     TEXT        NOT NULL DEFAULT 'open' CHECK (status IN ('open','allowed','hidden')),
    decided_by UUID        REFERENCES admin_users(id) ON DELETE SET NULL,
    decided_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS pp_clue_holds_open_idx ON pp_clue_holds (created_at) WHERE status = 'open';

CREATE TABLE IF NOT EXISTS pp_plays (
    id               UUID PRIMARY KEY,                -- client-minted v4
    hunt_id          UUID        REFERENCES pp_hunts(id) ON DELETE SET NULL,
    share_id         UUID        REFERENCES pp_shares(id) ON DELETE SET NULL,
    player_account   UUID        NOT NULL REFERENCES parents(id),
    child_id         UUID        REFERENCES children(id) ON DELETE SET NULL,
    title_snapshot   TEXT        NOT NULL CHECK (char_length(title_snapshot) BETWEEN 1 AND 40),
    clue_count       SMALLINT    NOT NULL CHECK (clue_count BETWEEN 3 AND 11),
    found            SMALLINT    NOT NULL DEFAULT 0,
    crossed_layers   BOOLEAN     NOT NULL DEFAULT FALSE,
    started_at       TIMESTAMPTZ NOT NULL,
    last_progress_at TIMESTAMPTZ,
    finished_at      TIMESTAMPTZ,
    duration_s       INTEGER     CHECK (duration_s BETWEEN 0 AND 86400),
    CHECK (found BETWEEN 0 AND clue_count)
);
CREATE INDEX IF NOT EXISTS pp_plays_player_idx ON pp_plays (player_account, finished_at);

CREATE TABLE IF NOT EXISTS pp_blob_deletions (
    id         BIGSERIAL PRIMARY KEY,
    store      TEXT        NOT NULL CHECK (store IN ('private')),
    key        TEXT        NOT NULL,
    not_before TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    attempts   INTEGER     NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seeds (tasks B1.2 lists the exact rows): 32 components from design p12, 3 bases,
-- 4 templates (sekolah premium), draft riddles, 3 hunt ideas. Artwork is uploaded later.

INSERT INTO app_feature_flags (key, name, description, is_enabled) VALUES
    ('peta_petualangan', 'Peta Petualangan', 'Belajar › Peta Petualangan: peta bergambar dan perburuan harta.', FALSE),
    ('pp_sharing', 'Peta Petualangan: main bareng', 'Berbagi perburuan dengan keluarga lain lewat kode atau kirim langsung.', FALSE)
ON CONFLICT (key) DO NOTHING;
```
Notes: no `ON DELETE CASCADE` from `parents` matters, because deletion anonymises the parent row (deletion is explicit, D-DEL). `pp_maps.deleted_at` is a soft delete kept 30 days so a second phone learns about it; a daily job hard-deletes maps (and their hunts, clues, voices via the queue) 30 days after `deleted_at`.

### D-DOC. Map document (schema 1)
JSON object, strict: **any unknown key at any level is rejected** (`DOC_UNKNOWN_FIELD`). Raw request body ≤ 65,536 bytes (`DOC_TOO_LARGE`, 413); nesting depth ≤ 8 (object/array levels, root = 1; `DOC_TOO_DEEP`). Strings are UTF-8, trimmed, no control characters (U+0000–U+001F, U+007F).

| Field | Type and rule |
|---|---|
| `schema` | integer, must be `1` |
| `map_id` | UUID string, must equal the path id |
| `name` | 1–40 chars |
| `template` | `^[a-z][a-z0-9_]{1,31}$` |
| `pack` | `{ "id": "komponen", "version": int ≥ 0 }` (0 = bundled pack) |
| `grid` | `{ "cols": 8–32, "rows": 8–32, "cell": 25 }` (cell is always 25 in phase 1) |
| `layers` | 1–2 entries; `id` ∈ {`dalam`, `luar`}, unique; `kind` = `inside` for `dalam`, `outside` for `luar`; `base` = base id or `null` |
| `layers[].items` | `{ id, c, x, y, rot, by, room?, links? }`: `id` `^[a-z0-9]{1,12}$`; `c` component id; `x`,`y` int; `rot` ∈ {0,90,180,270} (non-zero only if component `rotatable`); `by` ∈ {`child`,`parent`}; `room` = room id on this layer; `links` = door id, only on components with `links_layer` |
| `layers[].paths` | `{ id, c, pts, by }`: `c` must be an `is_path` component; `pts` 2–30 points `[x, y]`, each inside the grid |
| `layers[].labels` | `{ id, text, x, y, by }`: `text` 1–24 chars; ≤ 20 per layer |
| `layers[].rooms` | only on `dalam`: `{ id, name, kind, rect }`: `name` 1–24 chars; `kind` ∈ {`kamar`,`ruang_keluarga`,`dapur`,`kamar_mandi`,`toilet`,`garasi`,`balkon`,`tangga`,`kelas`,`perpustakaan`,`kantin`,`lainnya`}; `rect` = `[x, y, w, h]`, w,h ≥ 1, inside the grid; ≤ 12 per layer |
| `layers[].strokes` | free colouring (R2.10): `{ id, color, width, pts }`: `color` int 0–11 (palette index), `width` ∈ {1,2,3}, `pts` 2–60 points in quarter-cells (`0 ≤ x ≤ cols*4`, `0 ≤ y ≤ rows*4`); ≤ 40 per layer |
| `doors` | 0–3 entries `{ id, a:{layer,x,y}, b:{layer,x,y} }`: `id` `^door_[a-z0-9_]{1,16}$`; `a.layer ≠ b.layer`, both existing layers, cells inside the grid |
| `rev` | integer; ignored on input, set by the server on output |

Further rules (code `DOC_INVALID` with `problems[{path, code}]`): ids unique within their collection across the document (`DOC_DUPLICATE_ID`); items across all layers ≤ 300, paths ≤ 40 per layer (`DOC_LIMIT`); `c` exists in the latest published pack (or the bundled pack set when no pack is published) (`DOC_UNKNOWN_COMPONENT`); component `layer` matches (`dalam` only on `dalam`, `luar` only on `luar`, `keduanya` both) (`DOC_LAYER_MISMATCH`); item footprint inside the grid (`DOC_OUT_OF_BOUNDS`); references resolve (`DOC_BAD_REF`). Overlapping items are allowed (merges can create them). Hidden components (`visible=false`) remain valid. No field holds a name of a person by design; labels and room names are family-typed text (handled at share time, D-SHARE).

**Footprint.** Item with component `(w, h)` and `rot`: if `rot` ∈ {90, 270} then `(w, h) = (h, w)`. Cells `x ≤ cx ≤ x+w−1`, `y ≤ cy ≤ y+h−1`.

**Path cells.** For each consecutive pair of points, rasterise with this integer line algorithm (identical in Go and Dart), including both endpoints; the path's cells are the union:
```
dx = |x1-x0|, sx = x0<x1 ? 1 : -1, dy = -|y1-y0|, sy = y0<y1 ? 1 : -1, err = dx+dy
loop: emit (x0,y0); if x0==x1 && y0==y1 break; e2 = 2*err
      if e2 >= dy { err += dy; x0 += sx }
      if e2 <= dx { err += dx; y0 += sy }
```

### D-VAL. Hunt validator (`petualangan.Validate`, Dart `HuntValidator.validate`)
Signature: `Validate(doc MapDoc, hunt HuntInput, pack PackMeta, limits Limits, mode Mode) Result` where `Mode` ∈ {`save`, `ready`}, `Limits{MaxClues int}` (3 free, 10 Premium), `Result{Problems []Problem, Warnings []Warning, Clues []NormalizedClue}`. `Problem{Code, Position *int, Detail string}` (Detail = component id, room id or door id, never free text). Output order: by `Position` ascending (nil first), then `Code` ascending (byte order). Rules run on clues sorted by `position`; "clue" below means any entry, "riddle clue" excludes the treasure.

| # | Rule | Code |
|---|---|---|
| R1 | Positions are exactly 1..N with no gaps or repeats | `BAD_POSITIONS` (stop: no further rules) |
| R2 | Exactly one `is_treasure` and it is position N | `TREASURE_COUNT` / `TREASURE_NOT_LAST` |
| R3 | Riddle clues n = N−1: n < 2 → `TOO_FEW_CLUES`; n > 10 → `TOO_MANY_CLUES`; else n > `MaxClues` → `PREMIUM_REQUIRED` | as named |
| R4 | `kind` must be `riddle` | `KIND_NOT_AVAILABLE` |
| R5 | `layer` is a layer of the doc; `0 ≤ x < cols`, `0 ≤ y < rows` | `UNKNOWN_LAYER` / `OUT_OF_BOUNDS` (skip R7–R9 for that clue) |
| R6 | Doc has 2 layers and 0 doors → one `MAP_NEEDS_DOOR` (Position nil). For each clue i>1 on a different layer than clue i−1: the door is the **first** entry of `doors` whose `{a.layer, b.layer}` = `{layer(i−1), layer(i)}`; none → `NO_DOOR` at i | as named |
| R7 | Cell under the footprint of an item whose component has `blocking` | `BLOCKED_CELL` (Detail = component) |
| R8 | Cell within Chebyshev distance ≤ 1 of any cell of an item (footprint) or path (path cells) on the same layer whose component has `unsafe` | `UNSAFE_NEAR` (Detail = component; one problem per clue, the first offending component in document order: items then paths) |
| R9 | On `dalam`: cell inside a room rect whose `kind` ∈ UNSAFE_ROOM_KINDS = {`dapur`,`kamar_mandi`,`toilet`,`garasi`,`balkon`,`tangga`}, or whose normalised name (D-FILTER normalisation) contains a whole-word UNSAFE_ROOM_WORDS = {`dapur`,`kamar mandi`,`wc`,`toilet`,`garasi`,`balkon`,`tangga`} | `UNSAFE_ROOM` (Detail = room id) |
| R10 | Two clues on the same layer and cell | `DUPLICATE_CELL` (on the later position) |
| R11 | A clue needs at least one of: non-empty `text`, `riddle_id`, a stored voice | `EMPTY_CLUE` |
| R12 | `mode = ready`: all four checklist booleans true | `CHECKLIST_INCOMPLETE` |
| W1 | Clue filter (D-FILTER) on `text` (and stored transcript) | warning `TEXT_FLAGGED` with reasons; **never blocks** private hunts (the author is the parent; checklist item 2 is the parent's acknowledgement) |
| W2 | Clue `needs_move` true | warning `PIN_NEEDS_MOVE` |

Normalisation (server stores these; client values for these fields are ignored):
- **N1 `anchor_item`**: among items on the clue's layer whose component is not `unsafe` and not `is_path`, the one with the smallest Chebyshev distance from the clue cell to its footprint; ties → smaller footprint area, then smaller item id (byte order). Distance > 2 → `null`.
- **N2 `room_id`**: first room (document order) whose rect contains the cell, else `null`.
- **N3 `crosses_door`**: the door id chosen in R6 for clue i, else `null`.
- **N4 door prefix**: not stored; the app prefixes the spoken/printed clue with "Sekarang keluar lewat pintu depan!" (to `luar`) or "Sekarang masuk ke dalam rumah!" (to `dalam`) when `crosses_door` is set and the clue text does not already start with "Sekarang".

`save` mode returns problems but the draft is stored; `ready` mode with any problem → 422 `HUNT_INVALID`. Status `ready` also requires `map_rev` = current map `rev`. The server validator uses the **latest published pack manifest** (or the seeded component table when none is published yet); the app uses its newest local pack.

**Re-checks.** After `PUT /pp/maps/{id}` and after a pack publish, ready hunts of affected maps are re-validated in `ready` mode; any error → status `needs_review`, and clues failing R7–R9 get `needs_move = true`. The app shows "Pindahkan titik ini" on them; play is blocked until the parent fixes and re-readies the hunt.

### D-FILTER. Clue filter (`petualangan.Filter`, Dart `ClueFilter.check`)
Input: a string. Output: sorted unique reasons from {`ADDRESS`, `PHONE`, `RUDE`, `UNSAFE_PLACE`} (byte order). Word lists are data in `clue_filter_words.json` (`{"version":2,"unsafe_places":[…],"rude":[…],"fold":{"digit_runs":[…],"letter_runs":[…],"chars":{…}}}`), embedded with `go:embed` in Go and bundled as `assets/pp/clue_filter_words.json` in Dart (identical bytes, SHA pinned).

0. **Fold** (before every rule, on the original string): drop invisible and combining characters (Unicode categories Mn, Me, Cf), map other-script and styled digits and look-alike letters through the `fold` table, then lowercase.
1. **Normalise** `n`: fold (step 0), map each char not in `[a-z0-9]` to a space, collapse runs of spaces, trim. Example: "Jl. Melati no. 12" → "jl melati no 12".
2. **PHONE**: take the folded string, delete every run of characters that are neither letters nor digits (`[^\p{L}\p{N}]+`), then match `(^|[^0-9])(\+?62|0)8[0-9]{7,12}([^0-9]|$)`; or, in the same joined string, any run of ≥ 7 ASCII digits; or `n` contains a whole word in {`wa`,`whatsapp`,`telp`,`telepon`,`hp`,`nomor`} followed (within the next 2 words) by a word of ≥ 4 digits.
3. **ADDRESS**: `n` matches `(^| )(jl|jln|jalan|gg|gang|blok|no|nomor|rt|rw|kav|kavling|komplek|kompleks|perum|perumahan)( [a-z]+){0,3} [0-9]{1,4}( |$)`; or contains a whole 5-digit number `[1-9][0-9]{4}` (postal code).
4. **UNSAFE_PLACE**: `n` contains, as whole words (space-delimited, multi-word phrases allowed; the last word of an entry may carry one of the suffixes `nya`, `mu`, `ku`), any entry of `unsafe_places` (seed: `tangga`, `kompor`, `kolam`, `jalan raya`, `kamar mandi`, `bak mandi`, `dapur`, `garasi`, `balkon`, `sumur`, `selokan`, `got`, `sungai`, `atap`, `genteng`, `stopkontak`, `colokan`, `listrik`, `pagar tinggi`).
5. **RUDE**: build `r` from the original string: fold (step 0), map `@→a`, `$→s`, then normalise as in step 1 but keep digits, then map digits `0→o 1→i 3→e 4→a 5→s 7→t` (other digits become spaces), join any run of ≥ 3 consecutive one-letter words into one word (`a n j i n g` → `anjing`), and collapse every run of the same letter to one letter (`anjiiing` → `anjing`). Apply the same letter-run collapse to each list entry. Match entries as whole words in `r`.
Tests: `clue_filter_fixtures.json` (≥ 80 cases incl. Indonesian phone formats `0812-3456-7890`, `+62 812 3456 7890`, `62812…`, `(021) 555-1234`, `021 5551234`, address forms `Jl. Melati No. 12`, `Gg. Mawar 3`, `Perum Griya Blok C2 no 7`, `RT 03 RW 05`, postal codes, `tetangga` (no hit), `anak tangga` (hit), `jalan-jalan` (no hit), `jalan 3 langkah` (ADDRESS hit, accepted false positive)).

Where it runs: on hunt save (warnings only, W1), on riddle save in the backoffice (any hit → 422 `RIDDLE_TEXT_FLAGGED`; library riddles must be clean), on share create (holds, D-SHARE), on join `family_label` and share `nickname` (any hit → 422 `LABEL_FLAGGED`), and in the app as a pre-check that shows the same reasons before the parent shares.

### D-SAFE. Safety radius semantics
"Near" = Chebyshev distance ≤ 1 cell (8-neighbourhood) from any footprint cell of an unsafe item or any rasterised cell of an unsafe path, on the same layer only. A door cell is not unsafe by itself. Rooms of unsafe kinds are unsafe on their whole rect (no growth; walls already separate rooms). The editor paints the grown area with red hatching (R2.7) and refuses a tap there with the reason ("Dekat kompor: petunjuk tidak boleh di sini.", R3.7). Placing an unsafe component shows the red marker and toast "Kompor ditandai merah. Petunjuk tidak bisa ditaruh di dekatnya." (R2.7).

### D-MERGE. Map sync and merge (app)
The app keeps per map: `doc` (local), `base` (last doc acknowledged by the server, with `base_rev`), `dirty`. Save = `PUT /pp/maps/{id}` with `If-Match: base_rev` and the local doc. On 200 → `base = doc`, `base_rev = rev`. On 409 `REV_CONFLICT` the response carries `server {rev, doc}`; the app computes `merged = merge(base, local, server)`, sets `base = server`, `base_rev = server.rev`, and retries once; a second 409 leaves it dirty for the next sync (start, resume, 2 s after an edit, every 60 s while the editor is open).

`merge(B, L, S)` (pure Dart, tested):
- **Scalars** (`name`, `template`, `grid`, layer `base`, `pack.version` = max(L, S)): L's value if `L ≠ B`, else S's.
- **Layers**: union by id (S order, then L-only layers). A layer added on both sides keeps S's and merges its collections as below with B = empty.
- **Keyed collections** (items, paths, labels, rooms, strokes per layer; `doors` at top level), by `id`:
  - in B, missing in L or S → **deleted** (deletes win over moves and edits);
  - in B, L and S: L's version if `L ≠ B` (deep equality), else S's;
  - not in B, in S only → S's; in L only → L's; in both → L's.
  - Order: S's order, then L-only entries in L's order.
- **Limits after merge**: if the merged doc breaks a D-DOC limit, drop L-only entries newest-last (reverse L order) until valid; if still invalid, keep S and mark the local edit lost with a toast "Sebagian perubahan tidak tersimpan".
- Turn colours (`by`) travel with the entry.

### D-HUNT-SYNC. Hunts
Hunt editing needs the server gate and a connection (the editor shows "Perlu internet untuk menyimpan perburuan" offline). Drafts are also stored locally (`pp_hunts_local`) so nothing typed is lost; a queued save is sent only with a valid gate token (otherwise it waits for the next gate pass). `PUT /pp/hunts/{id}` uses `If-Match: <hunt rev>`; 409 returns the server hunt and the app asks "Perburuan ini diubah di HP lain. Pakai versi terbaru?" (no merge for hunts). Ready hunts are downloaded with clues, riddle audio and voice files for offline play (R4.10).

### D-PLAY. Play state machine (`PlayMachine`, pure Dart)
Clues `1..N`, `N` = treasure. State `(phase, i, found)`; persisted after every transition to `sqflite` table `pp_play_state` with `local_date` (device-local `yyyy-MM-dd`) and `play_id`.

| From | Event | To | Side effect |
|---|---|---|---|
| start | `START` | `clue(1)` (or `treasure` if N=1, impossible by R3) | new `play_id`; queue `POST …/plays` |
| `clue(i)`, i<N | `KETEMU` | `confirm(i)` | — |
| `confirm(i)` | `BELUM` | `clue(i)` | — |
| `confirm(i)` | `BENAR` | `move(i+1)` if clue i+1 has `crosses_door`; else `clue(i+1)` if i+1<N; else `treasure` | `found = i`; queue progress |
| `move(j)` | `MOVE_DONE` (tap or 3 s) | `clue(j)` if j<N else `treasure` | layer cross-fade |
| `treasure` | `KETEMU` ("Buka harta!") | `confirmTreasure` | — |
| `confirmTreasure` | `BELUM` | `treasure` | — |
| `confirmTreasure` | `BENAR` | `done` | `found = N`; queue finish; trophy |
| any | `RESUME(today)` | see below | — |

Resume: if no saved state or `local_date ≠ today` → fresh `START` (new play id; the old play stays unfinished on the server). Else `confirm(i)` resumes as `clue(i)`, `confirmTreasure` as `treasure`, `move(j)` as `move(j)` (banner again), others as saved. `done` is terminal; "Main lagi" = fresh `START`.
Map widget inputs during play: the layer of the current clue (`clue(i)`/`move(i)`/`treasure` → clue i's or N's layer), the cells of clues 1..found (green ticks), the avatar at clue `found`'s cell (none before the first find; on a layer switch the avatar is at that layer's door cell). **No other clue coordinates are passed to the map widget or to `Semantics`** (R4.1). Progress "`found` dari `N` ditemukan"; card title "Petunjuk i dari N−1" or "Petunjuk terakhir: harta karun!".

### D-SHARE. Sharing lifecycle
States: `pending_review` → `active` → `ended` | `revoked` (also `pending_review` → `revoked`, and `pending_review` → `ended` when not reviewed within 7 days). An `active` share can also be **paused** (computed, not a state; step 9).
1. **Create** (`POST /pp/hunts/{id}/shares`, gate, flag `pp_sharing`): hunt must be `ready`; at most 3 non-ended shares per hunt and 10 creations per account per day. Build the snapshot (below), run the filter on title, map name, labels, room names, clue texts → `pp_clue_holds(field=text|title)`; every clue with voice → copy the object to `pp/share/{share_id}/{snapshot_clue_id}.aac` in the private store, `pp_share_voices` row, and run the `Transcriber`; `ErrTranscriberUnavailable` or any filter hit on the transcript → hold `field=voice` reason `VOICE_UNREVIEWED` (plus hits). No holds → `active` now; holds → `pending_review` (no code yet).
2. **Activate**: `activated_at = now`, `access_until = now + 7 days`, issue a code (owner response or push `pp_share_ready`). Codes: 6 digits from `crypto/rand` (uniform 000000–999999), `code_hash` HMAC (M14), `code_expires_at = now + 24 h`, retry on unique violation (≤ 5). `POST /pp/shares/{id}/code` (gate) replaces the code (the old one stops at once); allowed only while `active`; every code expires at `min(issued + 24 h, access_until)`.
3. **Lookup / join** (guest, gate, flag): `lookup {code}` → if hash matches an `active` share, `code_expires_at > now`, owner ≠ caller, approved members < `max_families`, caller not `declined` → 200 preview + `lookup_token` (purpose token `pp_lookup`, 5 min, binds share id and caller). Anything else → 404 `CODE_INVALID` (one code for not found, expired, revoked, ended, full, declined: no enumeration signal). `join {lookup_token, family_label}` → member `requested` (idempotent), push `pp_join_request` to the owner. Max 20 open requests per share (then `CODE_INVALID`). A family that leaves and asks again within an hour does not push the owner again. Wrong codes are also capped at 3000 per hour over all accounts (429 `CODE_LOCKED` with `retry_after_s`).
4. **Decide** (owner, gate): approve (only if approved < max) / decline. Approve also creates the two `pp_family_links` rows if absent (owner's row labelled with `guest_label`; guest's row labelled "Keluarga {nickname}" when `show_nickname`, else "Teman arunika"). Push `pp_join_decided` to the guest.
5. **Direct send** (owner, gate): `POST /pp/shares/{id}/invites {link_id}` for a link the owner owns → member `invited` + push; guest accepts with `POST /pp/shares/{id}/accept` (gate) → `approved` (counts toward max).
6. **Access**: approved guests `GET /pp/shares/{id}/snapshot` while `active` and `now < access_until`; voice files via signed media URLs (10 min). Guests can `POST /pp/shares/{id}/leave`.
7. **End**: job every 5 min: `active` with `access_until ≤ now`, or `pending_review` created 7 days ago or more (its `access_until` stays null; reads treat it as ended even before the job runs) → `ended`, `code_hash = NULL`, enqueue share voice deletions; codes past `code_expires_at` → `code_hash = NULL`. `DELETE /pp/shares/{id}` (owner, gate) → `revoked`, same cleanup. Snapshot GET after end → 410 `SHARE_ENDED`; the app deletes its local copy on 410, on 404, and whenever `access_until` (stored with the copy) has passed, also offline.
8. **Moderation**: holds are decided in the backoffice; `allow` keeps the field; `hide` blanks it in the snapshot (`text = ""` / `has_voice = false` and the share voice deleted; a hidden title becomes "Perburuan dari teman"). When no open hold remains → activate (step 2) and push the owner; each `hide` also pushes `pp_hold_hidden` ("Satu petunjuk tidak dikirim. Kamu bisa mengubahnya lalu membagikan lagi.").
9. **Pause**: an `active` share is paused while the owner's hunt is not `ready`, or a pin of the frozen snapshot fails the validator against the owner's current map and library. It is worked out on every read, so it ends by itself. Both share shapes carry `paused`; snapshot and play start answer 410 `SHARE_PAUSED`; share media answers 404. The app deletes its offline copy as for `SHARE_ENDED`, says the hunt is being updated, and fetches it again once `paused` is false. Because the copy is frozen, an owner whose share stays paused must revoke and share again.
10. **Family removal** (`DELETE /pp/family-links/{id}`): removes both links and cuts each family off from the other's shares. Where the caller is the owner, the other family's `requested`/`invited`/`approved` memberships become `declined`; where the caller is the guest they become `left`. The app re-reads its received list and deletes copies it may no longer keep.

`nickname` and `family_label` refuse Unicode bidi control characters (422 `VALIDATION_FAILED`); the app strips them before sending.

**On the guest phone**: encrypted copies are also removed on logout, on a start while signed out, and when another account signs in. A download still running at logout keeps nothing. The hub checks the received list before its other refresh steps.

**Snapshot** (JSON, built by `petualangan.BuildSnapshot`):
```json
{"schema":1,"title":"Harta Karun di Rumah","from":"hamiz",
 "map":{"name":"Rumah hamiz","grid":{…},"pack":{"id":"komponen","version":4},"layers":[…],"doors":[…]},
 "clues":[{"id":"<new uuid>","position":1,"is_treasure":false,"layer":"dalam","x":1,"y":2,
           "anchor_component":"kasur","room_name":"Kamar hamiz","text":"…","has_voice":true,
           "voice_ms":8200,"crosses_door":null}],
 "clue_count":4}
```
Sanitising: drop every `by` field and all `strokes`; private tokens = the child's full name sequence and every token of `children.name` after the first with ≥ 3 letters, for **all** children of the owner; when `show_nickname=false`, also the nickname's tokens. Labels containing a private token (whole word, normalised) are removed; room names containing one become the default name of the room kind ("Kamar", "Ruang keluarga", …); map name containing one, or `show_nickname=false`, becomes "Peta dari teman"; title and clue texts get each private token replaced by "teman". `from` = nickname when `show_nickname`, else "teman". `nickname` default = first token of the first child's name; it must pass the filter. Riddle clues are resolved to their text; riddle audio (public content) is referenced by URL in the snapshot as `riddle_audio_url`.

### D-PACK. Pack format and SVG allow-list
Zip `packs/komponen/v{n}.zip` (public store) containing exactly: `manifest.json` and `svg/{component_or_base_id}.svg`. Manifest:
```json
{"pack":"komponen","version":4,"published_at":"…",
 "components":[{"id":"kasur","name":"Kasur","grp":"perabot","app_tab":"perabot","layer":"dalam","w":1,"h":2,
   "is_path":false,"unsafe":false,"blocking":false,"rotatable":true,"connects":false,"links_layer":false,
   "visible":true,"sort":10,"svg":"svg/kasur.svg","sha256":"…"}],
 "bases":[{"id":"halaman_v2","kind":"outside","svg":"svg/halaman_v2.svg","sha256":"…"}],
 "templates":[{"id":"rumah_halaman","name":"Rumah + halaman","layers":["dalam","luar"],"premium":false,"doc":{…}}]}
```
`GET /pp/packs/latest` returns `{version, url, sha256, size_bytes}`. Publishing (pp_content) refuses when any visible or used component lacks SVG, a component was removed compared with the previous pack (never happens: no delete route), zip > 3 MiB (target < 1.5 MB). The pack is immutable.

**SVG allow-list** (`petualangan.CheckSVG`, run on upload and again at publish; reject, never rewrite): size ≤ 40,960 bytes (bases 81,920); UTF-8; parsed with `encoding/xml` token stream (`Strict = true`, no entity map): reject `<!DOCTYPE`, `<!ENTITY`, any processing instruction other than the leading `<?xml …?>`, CDATA. Root `svg` with namespace `http://www.w3.org/2000/svg` and a `viewBox` of four numbers with positive width/height. Elements allowed (local names): `svg, g, defs, title, desc, path, rect, circle, ellipse, line, polyline, polygon, linearGradient, radialGradient, stop, clipPath, use`. Attributes allowed: `id, class, d, x, y, x1, y1, x2, y2, cx, cy, r, rx, ry, width, height, points, viewBox, preserveAspectRatio, transform, fill, fill-opacity, fill-rule, stroke, stroke-width, stroke-opacity, stroke-linecap, stroke-linejoin, stroke-miterlimit, stroke-dasharray, opacity, offset, stop-color, stop-opacity, gradientUnits, gradientTransform, spreadMethod, fx, fy, clip-path, clipPathUnits, href, xlink:href, xmlns, xmlns:xlink, version, style`. `href`/`xlink:href` must match `^#[A-Za-z_][A-Za-z0-9_\-]*$`; any attribute value containing `url(` must be exactly `url(#id)`; `style` is parsed as `prop:value;…` with props limited to the presentation attributes above and values without `url(` (except `url(#id)`), `expression`, `@`, `\`, `/*`; any attribute name starting with `on` is rejected (also by the allow-list). Element count ≤ 2,000; nesting ≤ 20; at most 50 `<use>` elements (`too_many_uses`), and no `<use>` may target an element that is or contains a `<use>` (`use_nested`, which also rules out cycles). Errors name the first offending element or attribute.
The app re-checks each SVG with the same rules (Dart `SvgAllowList.check`, shared fixtures `svg_fixtures.json`) before parsing it with `flutter_svg`; a failing file renders a grey placeholder tile.

**App zip handling** (`PackCache.install`): download over HTTPS to a temp file; size ≤ 3 MiB and SHA-256 = the value from `GET /pp/packs/latest` before opening; read with `archive` `ZipDecoder` in a background isolate; reject the whole pack if: > 200 entries, any entry name not matching `^(manifest\.json|svg/[a-z][a-z0-9_]{1,31}\.svg)$` (this rules out `..`, absolute paths, backslashes, directories and symlinks), a duplicate name, uncompressed entry > 100 KiB (manifest 512 KiB), total uncompressed > 8 MiB, or a manifest `sha256` mismatch per SVG. Files are written to `getApplicationSupportDirectory()/pp_packs/v{n}/` using paths built from the validated component id (never from the entry name), then the directory is atomically renamed from `v{n}.tmp`. Keep the newest two versions plus the bundled pack (`assets/pp/pack_bundled.zip`, version 0, checked by the same code).

### D-VOICE. Voice clues
Recorded in the app with `record` (`AudioEncoder.aacAdts`, 32 kbps, mono, 16 kHz, auto-stop at 30 s). Upload `POST /pp/clues/{id}/voice` (gate) multipart field `file`: request capped by `http.MaxBytesReader` at 200 KiB; bytes must parse as ADTS AAC frames from the first byte to the last (no ID3, no trailing data), duration ≤ 30.5 s, ≥ 0.3 s; anything else 422 `VOICE_INVALID` (`reason`: `too_large`, `not_aac`, `too_long`, `too_short`). The key is generated by the server: `pp/voice/{account_id}/{hunt_id}/{clue_id}/{16 random hex}.aac` — no client string enters the key. Replacing a voice enqueues the old key for deletion. Download: `GET /pp/clues/{id}/voice` (owner) → `{url, expires_at}` where `url = {API_BASE}/pp/media/{token}`; token = purpose token `pp_media` (HS256, `exp` 10 min) with claims `k` (key) and `uid`. `GET /pp/media/{token}` serves the bytes with `Content-Type: audio/aac`, `Cache-Control: private, no-store`, `X-Content-Type-Options: nosniff`; only keys under `pp/voice/` or `pp/share/` are served. Role-swap mode (child hides for the parent) hides recording: the child's voice is never recorded (gap G10).

### D-LIMITS. Free vs Akses Premium (server-enforced, app mirrors)
- Maps: free accounts may have 2 non-deleted maps; creating a third → 403 `PREMIUM_REQUIRED` `{limit:"maps"}`. Losing Premium keeps every existing map editable and playable; only new maps are blocked.
- Clues: R3 above (`PREMIUM_REQUIRED` problem). A ready hunt with > 3 clues stays playable after Premium ends; saving changes to it needs ≤ 3 clues or Premium.
- Templates and ideas with `premium=true`: creating a map from them or applying them → 403 `PREMIUM_REQUIRED`.
- Sharing, recorded voice: free.
- The app shows upgrade offers only after the parent gate (existing `/premium` route behind `ParentalGateGuard`), never on child screens (lock icons only, with "Minta Ayah atau Ibu").

### D-ROLES. Backoffice roles
`middlewares.RequireAdminFeatureRole(db, roles ...string)` reads `admin_feature_roles` per request; 403 `ROLE_REQUIRED`. `pp_content`: components, bases, packs, riddles, templates, ideas, stats. `pp_moderator`: holds (list, read, voice, decide), stats. `GET /admin/me/feature-roles` for the menu. Grants: `PUT /admin/admins/{id}/feature-roles {roles:[]}` needs `publisher` (audited, `AuditRoleChange`). Every hold decision and pack publish is audited.

### D-DEL. Account deletion
Inside the existing transaction, before children are deleted: collect voice keys (`pp_clues.voice_key` of the account's hunts, `pp_share_voices.voice_key` of its shares) into `pp_blob_deletions`; delete `pp_clue_holds`/`pp_share_voices`/`pp_share_members` of owned shares, `pp_shares` owned, `pp_share_members` where guest, `pp_family_links` where `account_id` or `peer_account_id`, `pp_plays` where `player_account` (and set `child_id` NULL happens by FK), `pp_clues` and `pp_hunts` of the account, `pp_maps` of the account. The blob job deletes the objects after commit (retries with backoff, delay doubling from 2 minutes up to 24 hours, retried for as long as it fails; from the 10th failure each one is logged as an alert; longest-due rows first). The app wipes `pp.db`, pack cache (except bundled), received snapshots, voice files and the share key from secure storage (`wipePpData()`), next to `wipeMomenData()`.

### D-LOG. Logging
Never log: map documents, labels, room names, clue text, transcripts, share codes, lookup/gate/media tokens, nicknames, family labels, voice bytes. Log ids, counts, codes of errors. A test captures `slog` output for share create/join/hold flows and asserts none of the request strings appears.

## SECURITY
Threat model: attackers are (a) another arunika account (curious or malicious parent), (b) a child holding the parent's phone, (c) an outsider with a stolen access token, (d) a malicious or compromised admin account or uploaded artwork, (e) a network observer (TLS assumed). Assets: home map (where a child lives), clue texts and voices, the playdate relationship, child names.

| # | Threat | Control | Test (name in test-matrix) |
|---|---|---|---|
| S1 | **IDOR** on any route: reading or changing another account's map/hunt/clue/voice/play/share/member/link/hold | Every service query filters by `account_id`/`owner_account`/`player_account`/`guest_account` = JWT user in the same SQL statement; foreign ids answer **404** (`NOT_FOUND`), never 403; guest access needs an `approved` member row; admin routes need a feature role. | `TestPpIDOR_AllRoutes` (table-driven: every `/pp/*` route with account B's token on A's ids → 404, and DB unchanged) |
| S2 | **Share-code brute force** | 1e6 code space; codes live ≤ 24 h; per account 10 failed lookups/hour → 1 h lock (429 `CODE_LOCKED`), 3000 wrong codes/hour over all accounts, per IP (IPv6: per /64) 30 lookups/hour; Redis down → 503 (fail closed); joining still needs the owner's approval; lookup needs the gate. | `TestPpCodeLockAfter10Failures`, `TestPpLookupPerIPLimit`, `TestPpLookupRedisDownFailsClosed` |
| S3 | **Code enumeration** via different answers | One 404 `CODE_INVALID` for not found, expired, revoked, ended, full, declined; constant-shape body; no timing branch on DB miss vs expiry (single indexed lookup then checks). | `TestPpLookupUniformErrors` |
| S4 | **Gate bypass** (child calls gated route; token replay from another account/session; expired token) | `RequireParentGate` on every gated route (router test enumerates them), token bound to `uid`+`sid`, 10 min `exp`, purpose-specific key; challenge answer stored as HMAC, 3 tries per challenge, 10 per 15 min lock. | `TestGateRequiredOnEveryGatedRoute`, `TestGateTokenOtherUserRejected`, `TestGateTokenOtherSessionRejected`, `TestGateTokenExpired`, `TestGateLockAfter10Wrong` |
| S5 | **Snapshot leakage** (non-member, declined, after expiry, after revoke; names or `by` inside) | Snapshot route checks approved member + `active` + `access_until`; sanitiser strips `by`, strokes, private name tokens; owner's hunt/map ids never in the snapshot; app stores snapshot AES-GCM encrypted (`cryptography`, key in `flutter_secure_storage` `pp_share_key_v1`) and deletes on 404/410/expiry. | `TestPpSnapshotAccessMatrix`, `TestPpSnapshotSanitised`, `TestPpSnapshotAfterRevoke410`, app `share_store_test` (encrypt, expiry wipe offline) |
| S6 | **Voice leakage/expiry** | Private store; media tokens 10 min, bound to a key prefix; share copies deleted at end/revoke; owner voices deleted with the clue/hunt/map/account. | `TestPpMediaTokenExpires`, `TestPpShareEndDeletesVoices`, `TestPpHuntDeleteQueuesVoice` |
| S7 | **Mass assignment** | Request structs per route with `DisallowUnknownFields`; server-owned fields (`rev`, `status`, `anchor_item`, `room_id`, `crosses_door`, `needs_move`, `voice_*`, `account_id`, `owner_account`, `access_until`, codes) never bound from input; map doc strict schema. | `TestPpUnknownFieldRejected`, `TestPpServerFieldsIgnored` |
| S8 | **SVG XSS/XXE/SSRF** | Allow-list (D-PACK), DOCTYPE/ENTITY rejected, only `#id` references; backoffice previews SVG only through `<img src="blob:…">` (scripts never run in `<img>`), never `dangerouslySetInnerHTML`; app re-checks before `flutter_svg`. | `TestCheckSVG_Fixtures` (Go), `svg_allow_list_test.dart`, `ComponentPreview.test.tsx` (no inline svg) |
| S9 | **Zip handling / path traversal** in the app | D-PACK app rules (hash first, name regex, caps, paths from ids, temp dir + rename). | `pack_cache_test.dart` cases `zip_slip`, `absolute`, `backslash`, `too_many`, `bomb`, `hash_mismatch`, `duplicate` |
| S10 | **Voice upload abuse** (type, size, key injection) | `MaxBytesReader` 200 KiB, ADTS parse, duration caps, server-generated key, 30 uploads/hour/account, clue must belong to caller. | `TestPpVoiceRejectsMp4`, `TestPpVoiceTooLong`, `TestPpVoiceTooLarge413`, `TestPpVoiceKeyServerGenerated` |
| S11 | **JSON size/depth** | `MaxBytesReader` 64 KiB on map PUT/POST, 32 KiB on hunt PUT; depth counter before decode (streaming `json.Decoder.Token`, limit 8); limits on counts. | `TestPpDocTooLarge413`, `TestPpDocTooDeep`, `TestPpDocLimits` |
| S12 | **SQL injection** | GORM with bound parameters only; JSONB written as a value; no string-built SQL with input (admin list filters use whitelisted column maps). | `TestPpSQLInjectionStrings` (payloads in names, labels, codes, query params stored/handled literally) |
| S13 | **Role checks** in backoffice API | `RequireAdminFeatureRole` on every `/admin/pp/*`; router test asserts it. | `TestAdminPpRoutesNeedFeatureRole`, `TestAdminPpModeratorCannotPublish`, `TestAdminPpContentCannotDecideHolds` |
| S14 | **Rate limits** (abuse, cost) | New `UserRateLimit(rdb, prefix, limit, window, failClosed)` keyed by user id; table in api-contract.md. | `TestPpRateLimits` (one per limited route) |
| S15 | **PII in logs** | D-LOG. | `TestPpNoPIIInLogs` |
| S16 | **Account deletion** | D-DEL. | `TestAccountDeletionRemovesPp` (db), `TestPpBlobJobDeletes` |
| S17 | **Child privacy** (photos, GPS, names, child voice, child-facing upsell) | Doc schema has no image/URL/geo fields; no camera/location permission added; names stripped at share; nickname optional; role-swap disables recording; upgrade only after gate; Semantics during play exposes no future clue. | `TestPpDocRejectsUrlFields`, app `play_semantics_test`, `role_swap_no_record_test`, `no_paywall_on_child_screens_test` |
| S18 | **Moderation bypass** (share becomes active with open holds) | Activation only in the transaction that closes the last open hold; `code` route refuses `pending_review`. | `TestPpHeldShareHasNoCode`, `TestPpActivateAfterLastHold` |
| S19 | **Flag bypass** (sharing while `pp_sharing` off) | `RequireFlag(flags, "pp_sharing")` on share/lookup/join/invite/accept/code routes (403 `FEATURE_DISABLED`); `peta_petualangan` on all `/pp/*`. | `TestPpSharingFlagOff` |
| S20 | **Replay/duplication** of plays and creates | Client UUIDs are idempotency keys (same id + same owner → 200 existing); other owner → 409 `ID_CONFLICT`. | `TestPpCreateIdempotent` |

## Assumptions and gaps
Each has a default so work can start; changing a default needs product approval.

| # | Gap (source) | Default / action |
|---|---|---|
| G1 | No Indonesian speech-to-text vendor; no data terms for children's voices (RFC open question) | `Transcriber` interface; `NoTranscriber` in all environments. Every shared voice is held for a moderator to listen to (fail closed). A vendor needs a separate change with DPA review. |
| G2 | Recorded riddle voices (R6.6) and ~100 riddles for 40 components (PRD open question) | Humans write and record them. Seeded riddles are `draft` and are not offered until a voice is attached. Until then the editor offers only typed or recorded parent clues. |
| G3 | Parent gate strength: a math question is an age gate, not authentication | Server-issued 2-digit × 1-digit question (D-GATE). Product may later require password/Google re-auth (existing `/auth/reauth`) for sharing; the middleware accepts either token if added. |
| G4 | Illustrated SVG artwork for 32 components and 3 bases (R6.1, D4); style guide compliance | Humans supply. The app bundles a **placeholder** pack (simple shapes, task A4.4) so drawing works before artwork; first real pack published from the backoffice. |
| G5 | Rendering spike on a physical 2 GB Android phone (300 items, both layers, tilt) | Task 0.1 is a human task with a device; if < 55 fps, fall back: cache each layer as a `ui.Image` raster and repaint only overlays. |
| G6 | Lawyer review of the sharing consent text (PRD) | `pp_sharing` stays off in production until legal approves the copy in `pp_strings.dart` (tasks 0.5 and A10.1). |
| G7 | Jurnal Alam does not exist on this base (RFC `hunt_trophy`) | Trophies on the hub and treasure screen (M7); `TrophySink` gets a Jurnal Alam adapter when `feat/tanya-alam` merges. Treasure screen says "Masuk ke koleksi harta" instead of "Masuk ke Jurnal Alam" until then. |
| G8 | PRD R6.1 says "32 at launch" but lists no ids; design p12 lists 32 ids. Design p09 riddles mention "Rak TV", "Rak sepatu", "Jam dinding" that are not components; p09 idea "Pagi sebelum sekolah" uses "tas" and "rak sepatu" | Seed the 32 ids of p12. Riddles and ideas for objects that are not components are not seeded (content team may add components later). "Rak TV" maps to component `tv` (Meja TV). |
| G9 | Device TTS quality/availability for Indonesian (typed clues "read aloud", R2.2 spoken prompts) | `flutter_tts` with `id-ID`; without the voice, prompts are written only and typed clues show text only; recorded voice still works. |
| G10 | Role swap: child "hides for a parent" — recording a child's voice would send it to the server | Recording disabled in role-swap; child chooses library riddles or the parent types. |
| G11 | Access end: PRD R5.6 "7 days after the share" vs design p05 "7 hari setelah main bareng" | 7 days after activation (the earlier, safer one). |
| G12 | Free-tier and downgrade behaviour (PRD open question on limits; nothing on downgrade) | D-LIMITS. |
| G13 | Text filter on private hunts: RFC rule 5 "on save"; design riddle for perosotan contains "Naik tangga" which the filter flags | Private hunts: warnings only. Library riddles must pass the filter (seed rewritten: "Naik pelan-pelan, lalu meluncur. Cari di ujung bawahku!"). |
| G14 | Unsafe rooms: RFC = dapur, kamar mandi; backoffice p09 adds garasi, tangga, kolam, jalan; balkon not mentioned | UNSAFE_ROOM_KINDS includes `balkon` and `toilet` too (safer); kolam/jalan are components, not rooms. |
| G15 | "Garasi" in clue text: p10 flags "garasi" only via address; filter list | `garasi` is in `unsafe_places`. |
| G16 | Rude-word list content (R5.7) | Content team supplies; seed list is a small placeholder in `clue_filter_words.json`; changing it changes the pinned SHA in both repos. |
| G17 | Private R2 bucket and credentials (ops) | New env `MEDIA_PRIVATE_DRIVER` (`local`/`r2`), `MEDIA_PRIVATE_S3_BUCKET` (+ reuse endpoint/keys or separate keys), `MEDIA_PRIVATE_LOCAL_DIR`; in production the API refuses to start when the private driver is `local` or the private bucket equals the public one. Ops creates the bucket with no public access. |
| G18 | Hunt editing offline (RFC "drawing and playing never wait"; hunt editor is gated) | Hunt save needs a connection (gate is server-side). Drafts stay local. Drawing and playing work offline. |
| G19 | Hunts over two maps (PRD/RFC open question) | Not supported. |
| G20 | Design p08 shows Sekolah without a lock; PRD makes it Premium | Lock badge on Sekolah for free accounts; tapping opens the gate then `/premium`. |
| G21 | Counting in play: design shows "Petunjuk 1 dari 3" and "x dari 4 ditemukan" | Kept as is: riddle clues counted for the card, treasure included in progress (D-PLAY). |
| G22 | Child "who drew" identity: RFC stores only `child`/`parent` | Avatars show the child's initial and "A"/"I" for the parent label chosen in the turn switch (Ayah/Ibu), from local settings only. |
| G23 | Who is "Ayah" vs "Ibu" on a shared account (one account, several phones) | Parent label chosen per phone in the turn switch (stored locally `pp_parent_label`), default "Ayah". |
| G24 | Pack size budget with phase 2 art (RFC open question) | Cap 3 MiB, target 1.5 MB, enforced at publish. |
| G25 | Analytics for PRD metrics (first map completion, inside/outside use, playdate conversion) | Server-derived counts in `GET /admin/pp/stats` from `pp_maps`, `pp_hunts`, `pp_plays`, `pp_shares`; no new client analytics events. |
| G26 | Backoffice "dipakai" counts per component | Computed on request from `pp_maps.doc` with a 10-minute in-memory cache. |
| G27 | Unmerged migration collisions: `origin/feat/tanya-alam` (V72–V74), `origin/feat/backoffice-roles` (V71, renames roles) | Out of this change; flagged in Risks. V79 is free on every branch today. |
| G28 | Silent push on pack publish needs FCM topic subscription | App subscribes to topic `pp_pack` when the flag is on; failure is harmless (polling covers it). |

## Risks / Trade-offs
- Rendering 300 SVG items at 60 fps on 2 GB phones is unproven → spike first (task 0.1), raster fallback (A5.2).
- No STT means every shared voice waits for a human → moderator staffing before `pp_sharing` goes on; share UI explains "Rekaman suara diperiksa dulu oleh tim arunika (biasanya kurang dari 24 jam)".
- Math gate is weak by nature → G3.
- Placeholder art may ship by accident → backoffice publish refuses components without uploaded SVG; the bundled placeholder pack is version 0 and is replaced by any published pack.
- Role model churn (`feat/backoffice-roles`) → feature roles live in their own table; the grant route's `publisher` check must accept `admin` after that branch merges (task B13.4 notes it).
- Migration numbering: whichever of tanya-alam / backoffice-roles merges after this must renumber above V79.
- New dependencies `flutter_svg`, `flutter_tts` raise APK size → check against the `apk-size-optimization` budget (task A13.3).

## Migration Plan
1. Deploy backend (V79, flags off). 2. Content team uploads artwork, records riddles, publishes pack v1 (staging). 3. App release with both flags off. 4. Rendering spike sign-off. 5. Staging: `peta_petualangan` on for internal families. 6. Production closed beta: `peta_petualangan` on (sharing off). 7. Legal approves consent text, moderators staffed → `pp_sharing` on.
Rollback: flags off (cards and routes disappear, sharing routes refuse); tables are additive.
