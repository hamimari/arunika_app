## Why
The updated PRD, RFC and design (17 Dec 2026, files marked "(2)", which supersede "(1)") make **Peta**, an illustrated path for each year of age with month stones, photo pins, note pins, tradition flags and letters, the only view of the Momen tab. The old list stays as **Semua momen**, reached from the tab menu.

Sources: `PRD — Momen Tumbuh (2).md` (R1, R6.4, R9), `RFC — Momen Tumbuh (2).md` (Peta map), `Momen Tumbuh (2).html` (map, month sheet, Semua momen, "Tema peta tahun 1–8").

## What Changes
- **App:** the Momen tab opens the year map (no view switch); Surat untuk anak row above it and a post box and envelopes on it; photo pins and folded-note pins; flags, child avatar, year switcher; month sheet with photos and notes; **Semua momen** sub-page from the tab menu; past year 8 the tab shows Semua momen; reduce-motion and TalkBack support.
- **Backend:** content type `map_theme` (one landscape per year of age, 1–8), returned by `GET /momen/content`; events get an optional `month` so flags can be placed; seed all eight landscapes (Kebun, Pantai, Hutan, Sawah, Gunung, Kota kecil, Laut, Langit malam) as live, each with label colours and position.
- **Backoffice:** "Tema peta" tab in Konten dan pengingat with preview; "Bulan di peta" field on events.

## Not in this change
- **Mode Anak child map (R7, R9 child version, board 12).** Mode Anak does not exist in the app, backend or backoffice, so there is no place to open the map from. `add-momen-tumbuh` already defers the Mode Anak slideshow for this reason; the child map replaces that slideshow when Mode Anak is built. The map widget is written so it can be reused there.

## Impact
- Depends on `add-momen-tumbuh` (not yet released or archived).
- Migration: `map_theme` is added by editing the unreleased `V78__create_momen_tumbuh.sql` instead of adding V79. Local databases that already ran V78 must be recreated.
- `feat/peta-petualangan(-rebase)` contains an older copy of Momen (there numbered V80) and will need these commits brought over later.
