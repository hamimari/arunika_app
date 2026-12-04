## Why
Belajar Huruf teaches the shapes and sounds of A–Z, but a child never connects a letter to the things around them. Berburu Huruf ("letter hunt") turns the house into the lesson: the child gets a letter (or syllable), finds an object that starts with it, photographs it, and the app spells the word back with syllables, sound and English. It is the first Belajar feature that needs Akses Premium for its deeper levels, so it also gives parents a reason to subscribe. Every basic Huruf letter becomes free at the same time.

Sources: `RFC — Berburu Huruf.md` (Nov 18, 2026) and the designs `Berburu Huruf - alur main.png` (Misi, Kamera, Benar, Bukan itu, Susun), `Berburu Huruf - lainnya.png` (Huruf hub, Kamus Rumahku, Laporan, Premium) and `Berburu Huruf - backoffice.png` (Bank kata, Mutu pengenalan).

## What Changes
**App (`arunika_app`)**
- Belajar Huruf hub is redesigned (design 6): a "Berburu Huruf" mission card on top ("Misi hari ini: cari benda yang dimulai dengan B", "Mulai berburu", "Gratis 1 kali hari ini"), a "Kamus Rumahku" strip, a "Huruf dasar · gratis" continue card, and the A–Z grid with a green dot on letters that have a Kamus entry. Every basic letter is free; locks and the "Gratis" chip on letters go away.
- New feature module `lib/features/berburu_huruf/` with the screens BhMisi (levels 1–3, hints, safety note, "Ganti huruf"), BhKamera (camera with framing box), BhBenar (spelling playback, "Simpan ke Kamus Rumahku"), BhBukan ("Hmm, ini gelas!", save to the other letter's page, 3 suggestions, "Bukan gelas? Beri tahu kami"), the 3-picture picker, BhSusun (level 3 letter building), BhKamus (Kamus Rumahku), BhLaporan (parent report behind the parental gate) and BhPaywall (Akses Premium sheet).
- Recognition pipeline: on-device ML Kit image labelling mapped to the word bank (≥ 0.80 and in the bank → done); otherwise a face-blurred 512 px JPEG goes to the server, which may only choose among ~20 candidate words; otherwise the child picks from 3 pictures. Offline and unsure goes straight to the picker.
- `CheckBloc` states `aiming → checkingLocal → checkingServer → picking → right | otherLetter | unsafe | failed`.
- Word pack (≈600 words, labels, syllables, audio URLs) downloaded after the first hunt and refreshed by ETag. Kamus photos stay in app documents; only metadata (word, letter, date) syncs.
- Offline: levels 1 and 3 work offline; results queue and sync; a signed daily quota token allows one offline hunt for free users.
- New fail-closed feature flag `bh_enabled`.

**Backend (`arunika-backend`)**
- Migration with `bh_words`, `bh_checks`, `bh_kamus`, `bh_letter_stats`, `bh_hunts`, `bh_hunt_quota`, `bh_missing_labels`, `bh_pack_meta`, the `bh_enabled` flag (off) and a starter word bank.
- App API: `GET /bh/pack`, `GET /children/:childId/bh/quota`, `POST /children/:childId/bh/hunts`, `POST /children/:childId/bh/checks/server`, `POST /children/:childId/bh/checks`, `POST /children/:childId/bh/checks/:id/report`, `GET|PUT /children/:childId/bh/kamus`, `POST /children/:childId/bh/kamus/export`, `GET /children/:childId/bh/report?week=`.
- Free quota of 1 hunt per child per Asia/Jakarta day (counted on the first recorded check), `402 {reason:"quota", resets_at}`; levels 2–3, bilingual audio, Kamus PDF and the full report need the existing `premium` subscription.
- Server vision check behind a `VisionClassifier` interface (provider chosen in the spike; `none` by default answers "unsure" so the app uses the picker). Image is processed in memory and never stored. Rate limits 30/day and 3/minute per child.
- Mastery recomputed per check and in a nightly job (lancar = ≥ 3 right checks + 1 built word, no confusion, last 14 days).
- Admin API: `/admin/bh/words` (list, create, update, CSV import), `/admin/bh/quality`.
- **BREAKING (admin):** the Belajar Huruf free letter is removed: `letters.is_free` is dropped, `set-free`/`unset-free` routes are removed and every published letter is open to every signed-in user. The manifest keeps `is_free: true` and `locked: false` for older apps.
- Account deletion removes the child's Berburu Huruf rows.

**Backoffice (`arunika-backoffice`)**
- New menu group "Berburu Huruf" with **Bank kata** (A–Z filter, table with Kata / Suku kata / English / Label pengenalan / Status, side editor, audio upload and playback, "Impor CSV", "+ Kata baru") and **Mutu pengenalan** (7/30/90-day stats, misrecognised words with actions, missing words with "Tambah ke bank", the checking rules).
- The "Gratis" chip and the free toggle are removed from Belajar Huruf.

## Impact
- Affected specs (all ADDED): `berburu-huruf-api`, `berburu-huruf-admin`, `berburu-huruf-app`, `berburu-huruf-backoffice`, `huruf-content-api` (all letters free), `app-feature-flags` (`bh_enabled`), `account-deletion` (Berburu Huruf data).
- Depends on `add-belajar-huruf` (letters, Belajar tab, asset uploads, roles/audit).
- Affected code:
  - `arunika-backend`: new `db/migrations/V76__create_berburu_huruf.sql`, `models/bh.go`, `services/bh_*.go`, `handlers/bh_handler.go`, `handlers/admin_bh_handler.go`; changed `routes/router.go`, `registry/registry.go`, `services/huruf_service.go`, `services/huruf_admin_service.go`, `handlers/admin_huruf_handler.go`, `models/letter.go`, `services/account_deletion_service.go`, `main.go`, `openapi.yaml`, `.env.example`, tests.
  - `arunika_app`: new `lib/features/berburu_huruf/`; changed `huruf_list_screen.dart`, `huruf_cubit.dart`, `huruf_detail_screen.dart`, `feature_flags_notifier.dart`, `api_paths.dart`, `locator.dart`, `pubspec.yaml`, Android/iOS camera permissions.
  - `arunika-backoffice`: new `src/api/bh.ts`, `src/pages/bh/`; changed `App.tsx`, `AppLayout.tsx`, Huruf list/editor, tests.
