## Why
For children aged 0–2 the app only records numbers (growth measurements). Parents keep the photos and the stories of those years in the phone gallery, WhatsApp chats or a paper baby book, which scatter or vanish with a lost phone. "Momen Tumbuh" gives them a journal inside Tumbuh: a photo and a short note per growth moment, ordered by the child's age, backed up to the family's own Google Drive, shareable as a card that carries "dibuat dengan arunika", and sealed letters for the child's future. It gives parents of babies a weekly reason to open arunika before Belajar applies, without arunika ever holding a moment photo.

Sources: `PRD — Momen Tumbuh.md` (R1–R8, Monetization, Child safety, Backoffice), `RFC — Momen Tumbuh.md` (Nov 20, 2026) and the design canvas `Momen Tumbuh.html` (boards MtLinimasa, MtSimpanCepat, MtTambah, MtBulanan, MtDetail, MtKartu, MtBagikanPublik, MtSurat, MtPenyimpanan, MtAnak, backoffice "Konten dan pengingat" and "Pemakaian dan dukungan").

The PRD and RFC build on systems that do not exist in the code (checked on `feat/momen-tumbuh`, based on `feat/laporan-orang-tua`): the Keluarga family/roles/devices module (Pemilik, Orang tua, Pengasuh, `devices`, `family_entitlements`), Mode Anak, a milestone checklist and MPASI logging, Drift, a `/v1` prefix and GoRouter routes for Tumbuh. This change builds Momen on what exists (one parent account that owns `children`, possibly signed in on several phones; `growth_measurements`; Akses Premium via `is_subscribed`; FCM push; the Tumbuh segments shell from Laporan Orang Tua) and leaves clean extension points for the rest. Every mismatch and its resolution is in design.md.

## What Changes
**Backend (`arunika-backend`)**
- Migration `V78__create_momen_tumbuh.sql`: `momen_devices` (per-install X25519 public key, author label Bunda/Ayah, trust state, sync heartbeat), `momen_family_keys` (family key wrapped per device), `momen_recovery_keys` (family key wrapped with the 24-word recovery code), `momen_records` (encrypted moment and letter records; only child, kind, tag, source, date, versions plain), `momen_letter_locks` (server-enforced open date for sealed letters), `momen_drive_links`, `momen_child_settings`, `momen_content` (backoffice ideas, events, reminders, card themes), `momen_events` (enum-only usage counters), `momen_reminder_log`, `momen_purge_state`, seed content from the design, and the `momen_enabled` flag (off).
- App API (JWT + `X-Momen-Device` header): device registration/approval, wrapped keys, recovery copy, record pull (`since` cursor) and versioned upsert/delete (409 returns the server copy), letter lock and time-locked key release, Drive link, device heartbeat, per-child settings, `GET /momen/content` (ETag) and `POST /momen/events`.
- Jobs: monthly "genap N bulan" (1–24 months) and yearly birthday push at 09.00 WIB, letter release push, "Lama tak ada momen" nudge, all idempotent through `momen_reminder_log`; daily purge of tombstones after 30 days.
- Admin API: CRUD and publish/deactivate of `momen_content` (publisher role to publish), 30-day usage counts, per-account Momen state (counts and statuses only), "minta sinkron ulang" and "kirim panduan sambung Drive" actions.
- Account deletion removes every Momen row.

**Backoffice (`arunika-backoffice`)**
- New menu group "Momen Tumbuh": **Konten dan pengingat** (tabs Ide momen per usia, Acara dan tradisi, Pengingat, Tema kartu; table, editor drawer with live preview, "Simpan dan terbitkan" / "Nonaktifkan") and **Pemakaian dan dukungan** (30-day KPIs, moment sources, "Kabari saya" count, account lookup with counts, statuses and the two support actions).
- User detail gets a "Momen" card with the same counts-only view.

**App (`arunika_app`, worktree `arunika_app_mt`)**
- Tumbuh gets a **Momen** segment between Pertumbuhan and Belajar (`TumbuhSegment.momen`), visible when `momen_enabled` is on.
- Timeline grouped by age month with filters, the monthly card, empty state with age ideas, and footer backup status; add/edit moment (1–5 photos or one ≤ 30 s video, title, note, ≤ 1 min voice note, date from the photo's EXIF, tag-specific fields, lock and "boleh dilihat nanti" switches); moment detail; delete (phone and Drive).
- Quick-save sheet after a growth measurement is saved, and a photo marker on the growth chart point; the prompt engine (one sheet per session, no repeats) is ready for milestone and MPASI sources when those features ship.
- Monthly photo camera with last month's photo as a 40% overlay and stickers, then the month strip and side-by-side comparison with weight and height.
- Share card drawn on the phone (themes, 1:1 / 4:5 / 9:16, nickname and size toggles), privacy check before public shares, hand-off through the OS share sheet, "Simpan ke galeri"; Premium themes for Akses Premium.
- Surat untuk anak: write, seal until 1/5/17 years or a date, envelope-only for other devices until the open date.
- Local-first storage (`sqflite` + app documents), end-to-end encrypted record sync, Google Drive backup (`drive.file`, `drive.appdata`), device approval and recovery code, storage screen with ZIP and PDF export and "Kabari saya".
- Push link type `momen` (monthly, letters, timeline, storage). New fail-closed flag `momen_enabled`.

**Out of scope (later changes):** Mode Anak slideshow "Waktu aku masih bayi" (no Mode Anak), milestone ticking and MPASI first-food prompts (features do not exist), Pengasuh/Orang tua roles (no Keluarga), the 15-second recap video (`ffmpeg_kit_flutter` is retired), background sync while the app is closed, key rotation after a device is revoked, the backoffice support-ticket list (no ticket system), iCloud and Album Keluarga storage, printing.

## Impact
- Affected specs (all ADDED): `momen-api`, `momen-reminders`, `momen-admin`, `momen-backoffice`, `momen-journal-app`, `momen-share-card`, `momen-storage-sync`, `momen-encryption`, `app-feature-flags` (`momen_enabled`), `account-deletion` (Momen data).
- Depends on `add-laporan-orang-tua` (Tumbuh segments shell, `notification_id` in push data) and `add-growth-tracking` (measurements, chart); neither is archived, so nothing is MODIFIED here.
- Affected code:
  - `arunika-backend`: new `db/migrations/V78__create_momen_tumbuh.sql`, `models/momen.go`, `services/momen_device_service.go`, `services/momen_record_service.go`, `services/momen_letter_service.go`, `services/momen_settings_service.go`, `services/momen_content.go`, `services/momen_events.go`, `services/momen_reminders.go`, `services/momen_admin_service.go`, `handlers/momen_handler.go`, `handlers/admin_momen_handler.go`, `middlewares/momen_device.go`; changed `routes/router.go`, `registry/registry.go`, `main.go`, `services/account_deletion_service.go`, `openapi.yaml`, tests.
  - `arunika-backoffice`: new `src/api/momen.ts`, `src/pages/momen/`, `src/pages/users/MomenStateCard.tsx`; changed `App.tsx`, `AppLayout.tsx`, `UserDetailPage.tsx`, `src/test/contract/openapi.yaml`, tests.
  - `arunika_app`: new `lib/features/momen/`, `assets/momen/bip39_english.txt`; changed `pubspec.yaml`, `tumbuh_screen.dart`, `main_shell.dart`, `growth_chart.dart`, `growth_screen.dart`, `growth_widgets.dart`, `profile_screen.dart`, `push_link.dart`, `push_notification_service.dart`, `feature_flags_notifier.dart`, `api_paths.dart`, `app_strings.dart`, `locator.dart`, `MainActivity.kt`, `AndroidManifest.xml`, `ios/Runner/Info.plist`, `test/contract/openapi.yaml`.
- Privacy: no photo, video or voice note reaches arunika's servers; titles, notes and letters reach them only as ciphertext. The privacy policy needs a line about encrypted note sync before the flag goes on (design.md, Decisions & Open Questions).
