## Context
The RFC is local-first: each parent phone holds the moments in a local database and the media in app storage; media back up to a Google Drive folder the family owns; the Go backend relays only encrypted text records and holds letter time locks. It assumes the Keluarga module (families, roles, `devices`, `family_entitlements`) and Mode Anak. What exists (checked in code on `feat/momen-tumbuh`, based on `feat/laporan-orang-tua`):

- **Accounts:** one parent account (`parents`) owns `children(parent_id)`. Child routes are `/children/:childId/...` with an ownership check that answers 404 `CHILD_NOT_FOUND`. No `/v1`, no families, no roles, no device registry, no timezone. Both parents of a family use the same account on their own phones today.
- **App child selection:** every feature uses the first child (`GrowthCubit.firstChildId`); no child switcher.
- **Tumbuh:** `lib/features/report/ui/tumbuh_screen.dart` shows segments Pertumbuhan · Belajar (`TumbuhSegment { growth, learning }`, `tumbuhSegment` notifier) when `report_v1` is on, else the bare `GrowthScreen`. Tab visible when `growth_tracking` or `report_v1` is on. `MainShellState.openTumbuh(segment:, week:)` opens it. Detail pages are pushed with `Navigator.of(context, rootNavigator: true).push(MaterialPageRoute…)`.
- **Growth:** `growth_measurements` + `GrowthCubit` (shared by Tumbuh and Beranda), `GrowthRepository.create` returns the created `GrowthMeasurement`, `openMeasurementForm` in `growth_widgets.dart`, `GrowthChart`/`ChartPoint(ageDays, value)` in `growth_chart.dart`.
- **No milestones, no MPASI, no Mode Anak, no Pengasuh** anywhere in the three repos.
- **App persistence:** `shared_preferences`, files, `flutter_secure_storage`; no SQLite/Drift. Deps already present: `camera`, `image`, `pdf`, `share_plus`, `just_audio`, `google_sign_in` 7 (ID token only, default scopes), `path_provider`, `crypto`.
- **Premium in the app:** `UserResponse.isSubscribed` (cached in `LocalProfileStorage`); paywall route `/premium` behind `ParentalGateGuard`.
- **Push:** backend `NotificationService.SendToUser(userID, type, PushMessage{Title, Body, Data})` stores a `notifications` row, adds `notification_id` to `Data`, sends FCM to every token of the user. App `PushLink.fromData` parses `link_type`/`link_id`; `PushNotificationService` routes them.
- **Jobs:** goroutines started from `main.go` (`startReportJobs`, tickers). Logs are `slog`.
- **Flags:** boolean rows in `app_feature_flags`; app `FeatureFlagsNotifier.failClosed`.
- **Admin:** `/admin/*` under `AdminAuthMiddleware`; publisher role read from DB per request (`AdminReportHandler.publisher`); `AuditService.Record`; uploads via `POST /admin/assets` (`content_assets`, square PNG/WebP).
- **Android:** `MainActivity : FlutterActivity` (must become `FlutterFragmentActivity` for `local_auth`), `minSdk 28`. The app ships on Google Play only.
- **Migrations:** highest is `V77__create_parent_report.sql`. Next free: **V78** (re-check with `ls db/migrations | sort -V` before creating).

## Goals / Non-Goals
- Goals: PRD Phase 1 for the first child on what exists: timeline, add/edit/delete, measurement quick-save and chart photo, monthly photo and birthdays, traditions from backoffice content, share card with privacy check, letters, local-first storage with E2E-encrypted text sync across the account's phones, Google Drive backup, ZIP/PDF export, "Kabari saya", backoffice content and counts-only support, reminders, `momen_enabled` flag.
- Non-Goals (each a later change once its prerequisite exists): Mode Anak slideshow (R7, `slideshow_packs`, `GET /v1/child/slideshow`), milestone tick sync and the milestone/MPASI quick-save triggers (R2.4, R3.1, R3.2), Pengasuh hiding and role checks, recap video (R5.8), direct Instagram/TikTok intents, background sync with the app closed, key rotation, iCloud, Album Keluarga storage, printing, support tickets, child switcher, search.

## RFC/PRD vs code: mismatches and resolutions
| # | RFC / PRD says | Code reality | Resolution |
|---|---|---|---|
| M1 | `/v1/momen/*`, family middleware, roles | No `/v1`, no families or roles | Paths `/momen/*` and `/children/:childId/momen/settings`; "family" = the parent account (`user_id`). Every call checks the JWT user; child-scoped calls use the existing ownership check (404). Column names use `user_id` so a later Keluarga change can add `family_id`. |
| M2 | Pemilik and Orang tua see Momen, Pengasuh gets 403 and no tab | No roles | Everyone signed in to the account is a parent. Copy "Nenek Sri (pengasuh) tidak melihat Momen." is dropped; PRD's Pengasuh rules are recorded for the Keluarga change. |
| M3 | Bunda and Ayah are two users; author shown per moment; letter readable only by the writer | One account on several phones | D2: each install registers a Momen device with an **author label** (`bunda`/`ayah`) chosen once. "Ditulis Bunda", "diubah Ayah" and the letter writer use that label. |
| M4 | `devices` table (existing) gets `x25519_public_key` | No device table | New `momen_devices` (id minted on device = the install's existing `report_device_id`, so one id per install). |
| M5 | Drift tables | No Drift, no codegen in the repo | D6: `sqflite` with hand-written SQL (`MomenDb`), no `build_runner`. Same tables as the RFC (`moments`, `moment_media`, `sync_queue`, `momen_kv`; Drive file ids live in `moment_media`). |
| M6 | `sodium_libs` (libsodium) | Not present | D3: `cryptography` (+ `cryptography_flutter`) for XChaCha20-Poly1305, X25519, HKDF, Argon2id; sealed box built as X25519 + HKDF + XChaCha20-Poly1305. No native libsodium build. |
| M7 | Milestone tick ↔ moment (R2.4, R3.1) and MPASI first food (R3.2) | Neither feature exists | Milestone and MPASI tags ship with their fields (milestone name from content ideas or free text; food + reaction). The quick-save engine takes typed events; only `measurementSaved` is wired now. |
| M8 | Mode Anak slideshow, `slideshow_packs`, child device token | No Mode Anak | Deferred. "Boleh dilihat {nama} nanti" is stored (default on) so the slideshow can use it later. |
| M9 | GoRouter routes `/tumbuh/:childId/momen/...` | Tumbuh is a shell tab segment; details are pushed routes | `TumbuhSegment.momen`; screens pushed with `Navigator.push`; `openMomen(MomenTarget)` on `MainShellState` for push links. |
| M10 | Blocs (`MomentTimelineBloc` …) | Repo uses Cubits | Same responsibilities as Cubits: `MomentTimelineCubit`, `MomentEditorCubit`, `QuickSavePromptCubit`, `MonthlyPhotoCubit`, `ShareCardCubit`, `LetterCubit`, `MomenSyncController`, `DriveConnectCubit`, `MomenSetupCubit`. |
| M11 | `workmanager` / BGTaskScheduler drain the queue | No background infra; Google tokens are awkward in background isolates | D7: sync runs in the foreground (start, resume, after each write, every 15 min while open). Status says "menunggu aplikasi dibuka" when items wait. |
| M12 | Family timezone; 09.00 local | No timezone stored | 09.00 Asia/Jakarta for everyone (as Laporan D4). WITA/WIT get it at 10.00/11.00 local. |
| M13 | `family_entitlements` for Premium themes | `is_subscribed` on the profile | App reads `LocalProfileStorage` profile `isSubscribed`. App-only check is accepted (RFC). |
| M14 | Recap video with `ffmpeg_kit_flutter` | Package retired (Apr 2025); ~30 MB per ABI against `apk-size-optimization` | Deferred. The share screen shows only "Foto". |
| M15 | "Kunci momen ini" needs the parent PIN or fingerprint | No parent PIN; parental gate is a math gate | `local_auth` with device credentials (fingerprint/face or the phone's own PIN). If the phone has no screen lock, the switch is disabled with a hint. |
| M16 | Pengaturan › Privasi for the public check | No such screen | Momen settings live in the storage screen ("Penyimpanan dan pengaturan Momen"). |
| M17 | Backoffice "Laporan masalah terbaru" | No support-ticket system | Not built; the usage page omits the table. |
| M18 | Backoffice family lookup "FAM-20931" | No family ids | Lookup by user id or email through the existing `GET /admin/users?search=`; the state card also sits on `UserDetailPage`. |
| M19 | `momen_content` status | Report tips use `draft/review/live` | `draft | live | inactive` matching "Simpan dan terbitkan" / "Nonaktifkan". Publishing and deactivating need the publisher role. |
| M20 | Instagram/TikTok button targets the package on Android | Share sheet only is simpler and matches PRD R5.2 | Every destination opens the OS share sheet; the destination only picks the default shape and whether the privacy check runs. |
| M21 | Video thumbnails | No thumbnail dependency | Video moments show a tinted tile with a play icon; their card is text-only on the theme. |

## Decisions

### D1. Data on the server (V78)
Only these fields are plain: `user_id`, `child_id`, `kind`, `tag`, `source`, `moment_date`, versions and timestamps (reminders and counts need them). Everything else (title, note, milestone name, food, reaction, media list with Drive file ids, lock and visible flags, author label of a moment, letter body) is inside `ciphertext`. A deleted record becomes a tombstone (ciphertext and nonce emptied, `deleted_at` set) and is purged after 30 days. A global sequence `momen_change_seq` stamps every write (`change_seq`), and pulls page by `since=<change_seq>` (no clock skew). `momen_purge_state.watermark` holds the highest purged `change_seq`; a pull with `0 < since < watermark` answers `full_resync: true` and the app reconciles its whole local set.

### D2. Devices and author labels
On first opening Momen, the app asks "Siapa yang memakai HP ini?" (Bunda / Ayah), creates an X25519 key pair and registers `POST /momen/devices {id, author_label, device_kind, public_key}`. The first device of an account with no family key becomes `trusted` and creates the family key. Later devices start `pending`; any trusted device that is open sees "Ayah ingin melihat Momen di HP baru" (from `GET /momen/devices`), and "Izinkan" wraps the family key for it (`POST /momen/devices/:id/approve`). Without a trusted device online, the new device recovers with the recovery code or Drive + PIN Momen (D3). All `/momen` calls except `GET /momen/content` carry `X-Momen-Device`; unknown → 403 `DEVICE_NOT_REGISTERED`, revoked → 403 `DEVICE_REVOKED`. Registration and `GET /momen/devices` accept a pending device. A device's author label is fixed; changing it means "Hapus HP ini" and registering again.

### D3. Encryption
- Library `cryptography` ^2.7 with `cryptography_flutter`. Family key: 32 random bytes, `key_version` starting at 1.
- **Wrap for a device** (`sealToDevice`): ephemeral X25519 pair; `shared = X25519(eph_sk, device_pk)`; `k = HKDF-SHA256(ikm: shared, salt: eph_pk‖device_pk, info: "arunika-momen-wrap-v1", 32 bytes)`; `nonce` 24 random bytes; `ct = XChaCha20-Poly1305(k, nonce, familyKey, aad: "momen-family-key|v{key_version}")`. Wire format: `0x01 ‖ eph_pk(32) ‖ nonce(24) ‖ ct+tag(48)` = 105 bytes, base64 in JSON.
- **Record**: `nonce` 24 random bytes; `ciphertext = XChaCha20-Poly1305(familyKey[key_version], nonce, utf8(json body), aad: "{record_id}|{kind}|{child_id}|{key_version}")`. Body max 64 KiB.
- **Moment body v1**: `{"v":1,"title":"…","note":"…","tag":"milestone|bebas|mpasi|tradisi|bulanan|ukur","source":"…","moment_date":"YYYY-MM-DD","milestone_label":null,"event_key":null,"event_name":null,"food":null,"reaction":null,"measurement_id":null,"sticker":null,"month_n":null,"locked":false,"visible_to_child":true,"author_label":"bunda","edited_by_label":null,"created_at":"…","cover":0,"media":[{"n":0,"kind":"photo|video|voice","name":"0.jpg","drive_file_id":null,"w":2560,"h":1920,"duration_ms":null,"bytes":812345,"sha256":"…"}],"field_updated_at":{"title":"…",…}}`.
- **Letter**: the record ciphertext (family key) holds the envelope `{"v":1,"title":"Untuk Nara di ulang tahun pertama","author_label":"ayah","written_at":"…","open_rule":"age1|age5|age17|date","open_on":"YYYY-MM-DD","sealed":"<base64 nonce‖ct of the letter body under the letter key>"}`; the letter body `{"text":"…","media":[…]}` is encrypted with a random per-letter key. The letter key, wrapped with the family key (`aad "letter|{record_id}"`), is stored by the writer device locally and on the server in `momen_letter_locks`. The server returns it to devices whose author label equals the writer label at any time, and to the others only from `open_on` (WIB date). This is a courtesy lock inside one account, documented as such.
- **Recovery code**: 24 BIP39 English words (256-bit entropy + checksum, word list bundled at `assets/momen/bip39_english.txt`). `rk = HKDF-SHA256(entropy, info "arunika-momen-recovery-v1")`; the family key wrapped with `rk` is stored by `PUT /momen/recovery`. Shown once after setup ("Simpan kode pemulihan"), with copy and a reminder on the storage screen until the parent confirms "Sudah saya simpan".
- **Drive + PIN Momen**: when Drive is connected the app offers "Buat PIN Momen" (6 digits); `pk = Argon2id(pin, salt16, memory 64 MiB, iterations 3, parallelism 1)`; the wrapped key goes to `momen_key_backup.json` in the Drive `appDataFolder`. Recovery: reconnect Drive, enter PIN.
- Private device key in `flutter_secure_storage` key `momen_device_sk_v1`; unwrapped family keys cached in secure storage `momen_family_keys_v1` (JSON `{version: base64}`).
- Revoking a device stops all server access for it (D2). Key rotation is deferred (Decisions & Open Questions).

### D4. Sync
- Push: each dirty local record is encrypted and sent `PUT /momen/records/:id` with `base_version` (0 for new). 200 → store the new `version`. 409 `VERSION_CONFLICT` returns the server copy: decrypt, merge per field by `field_updated_at` (later wins; ties → server), set `edited_by_label` to the other side's author when any of its fields won, re-PUT with the server version (max 3 tries, then leave dirty). 410 `RECORD_DELETED` → delete locally.
- Delete: `DELETE /momen/records/:id?base_version=` (tombstone). Local files and the record's Drive files are deleted by the deleting device; other devices delete local files when they pull the tombstone.
- Pull: `GET /momen/records?since=&limit=500` until `has_more` false; cursor saved in `momen_kv` after each page. A dirty local copy is merged as above; otherwise replaced. Records that fail to decrypt (unknown `key_version`) are kept as ciphertext in `momen_kv`-backed table `pending_records` and retried after keys refresh.
- Trigger: app start (after flags), resume, 2 s after any local write (debounced), every 15 min while foregrounded. One run at a time.
- After each run the device posts `POST /momen/heartbeat` (sync result code, pending uploads, Drive state); the response carries `resync_requested: true` when support asked for a re-sync, which makes the next run pull from cursor 0.

### D5. Google Drive
- Scopes `https://www.googleapis.com/auth/drive.file` and `…/drive.appdata` via `GoogleSignIn.instance.authorizationClient.authorizeScopes` (google_sign_in 7); requests through `googleapis` `DriveApi` with an `http` client that adds `authorizationHeaders`. Sign-in for Drive is independent of the arunika login method.
- First device to connect creates the folder "arunika · Momen keluarga" and one sub-folder per child named by the child's nickname; stores `folder_id` with `PUT /momen/drive-link`. Files: `{yyyy-MM-dd}_{momentId first 8}_{n}.{jpg|mp4|m4a}`, the original re-encoded file (no EXIF).
- Other devices: same Google account → use the folder directly. A different Google account → the device stores its Google email encrypted with the family key in `momen_devices.drive_account_ct`; the folder owner's device shares the folder with that email (`permissions.create`, role `writer`, `sendNotificationEmail: false`) on its next sync and records it in `shared_with`.
- Spike (tasks 0.1) decides whether `drive.file` lets the second account read files the first created. If it does not, fallback F1 (default): each device backs up its own photos to its own Drive folder, and a device without a local copy shows "Foto ada di HP {author}" instead of downloading. The code keeps both paths behind `DriveBackup.crossAccountRead` (a const set from the spike result).
- Uploads only on Wi-Fi unless "Cadangkan hanya lewat Wi-Fi" is off (`connectivity_plus`). Errors map to codes `drive_auth`, `drive_quota`, `drive_folder_missing` (recreate folder and re-upload), `drive_network`.

### D6. Local storage (app)
- `sqflite` database `momen.db`, version 1, tables:
  - `moments(id TEXT PK, child_id, kind, tag, source, moment_date TEXT, body TEXT /*plain JSON*/, version INT, deleted INT, dirty INT, updated_at TEXT)`
  - `moment_media(moment_id, n, kind, local_path, thumb_path, drive_file_id, upload_state /*none|pending|done|failed*/, bytes, sha256, PRIMARY KEY(moment_id, n))`
  - `sync_queue(id INTEGER PK, op /*put|delete|drive_upload|drive_delete*/, ref, attempts, next_at)`
  - `momen_kv(k TEXT PK, v TEXT)` (cursor, setup flags), `pending_records(id PK, json)`.
- Plain text locally inside the OS-encrypted app sandbox (RFC).
- Media in `getApplicationDocumentsDirectory()/momen/{childId}/{momentId}/{n}.jpg` plus `{n}_t.jpg` (512 px). Photos re-encoded with `image` in an isolate: bake orientation, longest side 2560, JPEG q85 (drops EXIF); capture date read first from EXIF `DateTimeOriginal` (JPEG only). Video stored as picked (≤ 30 s, checked with `video_player`), voice AAC `.m4a` via `record` (≤ 60 s).

### D7. App structure
`lib/features/momen/{data,crypto,sync,drive,bloc,ui}`; Cubits registered in `locator.dart`, provided at the shell like `GrowthCubit`. `MomenRepository` is the only writer to `MomenDb`; Cubits listen to its `changes` stream. Tumbuh: `TumbuhSegment { growth, momen, learning }`, displayed in that order for whichever features are on; when only one feature is on, its view is shown without segments (only growth → the existing full `GrowthScreen`). Default segment stays `learning` when it is on; push links and the timeline footer set `momen`.

### D8. Age and grouping
`MomenAge` (pure Dart, tested): completed months `m` and remainder days from birth date to the moment date with month-day clamping (birth on the 31st → last day of shorter months). Label "4 bln 3 mgg" (`m` bln + remainder/7 mgg; "4 bln" when weeks = 0; "{d} hari" under 1 month), detail label "4 bulan 3 minggu". Group key: "Bulan ke-{m+1}" for `m < 24`, then "Tahun ke-{years+1}"; group subtitle "19 Okt – 18 Nov 2026 · 4 momen". The two newest groups are expanded; older ones collapse into "Lihat bulan ke-{n} sampai lahir · {count} momen". Moment dates before birth or after today are rejected.

### D9. Reminders
Every 15 minutes `MomenReminderJob.RunOnce(now)` runs when `momen_enabled` is on and WIB time is 09:00–20:59. Candidates: children (not deleted) of parents with at least one trusted Momen device. Triggers from the live `momen_content` reminder rows (fallback built-in copy): `monthly` (month-day today, 1–24 months, setting `reminders_on`), `birthday` (birth day today, age 2–8 years), `letter_open` (lock `open_on <= today`, `released_at` null → set `released_at`), `inactive` (child ≤ 36 months, no record written for the child in 21 days, at most once per `cap_days`). Idempotency: `INSERT INTO momen_reminder_log … ON CONFLICT DO NOTHING`, continue only when inserted. Push `Data`: `{"link_type":"momen","link_id":"<child id>","target":"monthly|letters|timeline"}`.

### D10. Sharing
`ShareCard` widget (themes from content) rendered off-screen in a `RepaintBoundary` at 1080×1080, 1080×1350 or 1080×1920 logical px (pixelRatio so the PNG has exactly those pixels), re-encoded to JPEG q90 with `image` (no metadata) into `getTemporaryDirectory()/momen_share/`, shared with `SharePlus.instance.share(ShareParams(files: [XFile(path)]))`, and the temp file deleted when the call returns. "Simpan ke galeri" uses `gal` (`Gal.putImage`, add-only access). Locked moments have no share action. A card never prints the full name, birth date or location; weight/height only when switched on; "Si kecil" when the nickname switch is off.

### D11. Content and analytics
`GET /momen/content` returns live items grouped by type with an ETag (`sha256` of ids + `updated_at` of live rows); the app caches the JSON in `shared_preferences` and falls back to bundled defaults (the design's rows). Analytics go to `POST /momen/events` in batches of ≤ 100 from a `shared_preferences` queue (cap 500, oldest dropped); allowed events and props are enums only (tasks 1.9).

## Decisions & Open Questions
Each item has a chosen default so implementation can proceed; change the default only with product approval.

| # | Question (source) | Default chosen |
|---|---|---|
| Q1 | Does `drive.file` work across the two parents' Google accounts? (RFC spike) | Run the spike first (tasks 0.1). If it fails: fallback F1 (each device backs up its own photos; others show "Foto ada di HP {author}"). No `drive` full scope. |
| Q2 | iCloud for iPhone-only families in phase 1? (PRD, RFC) | No. iOS uses Google Drive like Android; the app ships on Google Play only, iOS must compile but is not release-tested here. |
| Q3 | Does encrypted note sync fit the privacy rule? (PRD) | Yes, with a line added to the privacy policy ("Catatan Momen disimpan terenkripsi; arunika tidak dapat membacanya; foto tidak pernah dikirim ke server"). Legal updates the versioned policy before `momen_enabled` goes on in production; this change does not edit legal documents. |
| Q4 | Can anyone besides the writer open a sealed letter early? (PRD) | No. Writer-label devices only until `open_on`; no override, also not for support. |
| Q5 | Conflict rule for two edits of one moment (RFC) | Per-field last-writer-wins by `field_updated_at`, with "diubah {author}" shown on the detail page. |
| Q6 | Single account vs Bunda/Ayah accounts | Author label per device (D2). Revisit when Keluarga ships. |
| Q7 | Milestone and MPASI prompts without those features | Tags and fields ship; prompts wait for the features (M7). Milestone picker lists content ideas with a `milestone_label` for the child's age plus "Tulis sendiri". |
| Q8 | Which PIN locks a moment? | Device credentials via `local_auth` (M15). PIN Momen is only for Drive key recovery. |
| Q9 | Background sync | Foreground only (M11). |
| Q10 | Key rotation after removing a device | Deferred; revocation blocks server access. Revisit with Keluarga "leave family". |
| Q11 | Recap video (Premium) | Deferred (M14). Premium value in phase 1 = Malam and Kebun themes. |
| Q12 | Multiple children | First child, as everywhere; records carry `child_id`; storage counts list every child that has local moments. |
| Q13 | Video limits | One video ≤ 30 s per moment, stored as picked, no transcoding; max 200 MB, else "Video terlalu besar". |
| Q14 | Monthly card on the timeline | Shown from the month-day for 7 days while no `bulanan` moment exists for that month (`month_n`). |
| Q15 | Grouping after 24 months | By age year ("Tahun ke-3"). |
| Q16 | Who gets reminders | Only accounts with ≥ 1 trusted Momen device; per-child switch `reminders_on` (default on). |
| Q17 | "Lama tak ada momen" reminder (backoffice design) | Built, cap from content (`cap_days` 21), children ≤ 36 months. |
| Q18 | Public check scope | Instagram/TikTok and Lainnya; not WhatsApp. Can be turned off per child setting `public_check_on` (applies to that child's cards). |
| Q19 | Are endpoints gated by the flag? | No: the app hides the feature and jobs check the flag (same as `report_v1`). |
| Q20 | Export size | ZIP streamed to a temp file with `archive`'s `ZipFileEncoder` (media + `momen.json` plain text, locked moments included only after device auth); PDF per age year with `pdf`, locked moments excluded. |
| Q21 | Rollout percentages (PRD 5% beta) | Flags are global booleans: staging with internal families, then production on. |
| Q22 | Content seeding | V78 seeds the design's rows (8 ideas, 8 events, 4 reminders, 6 themes) as `live`, `updated_by NULL`; the content team reviews them before the flag goes on. |
| Q23 | Event illustrations | `illustration_asset_id` (existing `content_assets`, PNG/WebP square). The app shows the illustration on tradition cards when present, else the theme's sticker. |
| Q24 | Drive setup guide action | A push "Sambungkan Google Drive supaya foto Momen aman" with `target: storage`, at most once per 24 h per account (409 `ALREADY_SENT`). |

## Risks / Trade-offs
- Parents skip Drive and lose photos with the phone → warning on the storage screen, reminder sheet after the 10th moment, recovery still brings back notes.
- A lost recovery code and no other device and no Drive PIN = notes unreadable → the code is shown with a confirmation step; storage screen reminds until confirmed.
- Courtesy-only letter lock inside one account → documented in the letter copy ("hanya HP penulis").
- `drive.file` cross-account uncertainty → spike first, fallback F1 keeps the feature useful.
- Foreground-only sync delays Ayah seeing a moment until both apps are opened → the status line names what waits.
- New dependencies (sqflite, cryptography, googleapis, local_auth, record, image_picker, video_player, gal, archive, connectivity_plus) increase APK size → check against `apk-size-optimization`'s budget in tasks 3.18.

## Migration Plan
1. Spike (0.1) and Google Cloud setup (0.2).
2. Deploy backend (V78 seeds content and `momen_enabled = false`). Nothing reads the tables yet.
3. Content team reviews the seeded content in "Konten dan pengingat".
4. Release the app (Momen hidden while the flag is off).
5. Privacy policy line published (Q3); turn `momen_enabled` on in staging for internal families (Android, two phones, two Google accounts), then production.
Rollback: turn `momen_enabled` off (segment hides, reminders stop). Local moments and Drive files stay on the families' phones and Drives; tables are additive.
