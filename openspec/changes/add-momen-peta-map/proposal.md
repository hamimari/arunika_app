## Why
The updated PRD, RFC and design (17 Dec 2026, files marked "(1)") give the Momen tab a second view of the same moments: **Peta**, an illustrated path for each year of age, with month stones, photo pins and tradition flags.

Sources: `PRD — Momen Tumbuh (1).md` (R9), `RFC — Momen Tumbuh (1).md` (Peta map), `Momen Tumbuh (1).html` (boards 10, 11, backoffice "Tema peta").

## What Changes
- **App:** `Linimasa | Peta` switch in the Momen tab; year map with 13 stops, pins, flags, child avatar, year switcher; month sheet; reduce-motion and TalkBack support.
- **Backend:** content type `map_theme` (one landscape per year of age, 1–8), returned by `GET /momen/content`; events get an optional `month` so flags can be placed; seed years 1 and 2 as live.
- **Backoffice:** "Tema peta" tab in Konten dan pengingat with preview; "Bulan di peta" field on events.

## Not in this change
- **Mode Anak child map (R7, R9 child version, board 12).** Mode Anak does not exist in the app, backend or backoffice, so there is no place to open the map from. `add-momen-tumbuh` already defers the Mode Anak slideshow for this reason; the child map replaces that slideshow when Mode Anak is built. The map widget is written so it can be reused there.
- Landscapes for years 3–8 (PRD phase 2); those years use the year 2 landscape until a theme is published.

## Impact
- Depends on `add-momen-tumbuh` (not yet released or archived).
- Migration: `map_theme` is added by editing the unreleased `V78__create_momen_tumbuh.sql` instead of adding V79. Local databases that already ran V78 must be recreated.
- `feat/peta-petualangan(-rebase)` contains an older copy of Momen (there numbered V80) and will need these commits brought over later.
