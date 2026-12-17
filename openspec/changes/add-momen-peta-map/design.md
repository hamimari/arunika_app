## Context
Momen is local-first; the map reads the same local moments as the timeline and adds no new family data and no new server calls apart from the existing content fetch.

## Decisions
- **One layout for all years, built into the app.** The 13 stop positions and the path spline are taken from design board 10 on a 390-wide grid and scaled to the screen. A map theme only changes colours, decorations and the end landmark. The RFC describes theme packs with their own stop positions, vector scenery JSON and PNG sprites; that needs an authoring tool and asset upload that do not exist, so it is left for when a designer delivers a second layout. **This is a deviation from the RFC.**
- **Theme payload:** `{year 1..8, name, landmark_label, sky, path, path_done, path_edge, ink, chip, label_y, scenery_url, cloud_url, butterfly_url, balloons_url, landmark_url}`. The five images are SVG, generated from design board 10 (all eight landscapes of the board "Tema peta tahun 1–8"; every image is a full 390 × 1640 canvas: static scenery, three moving layers that sway as a whole — `cloud_url` drifts, `butterfly_url` flutters, `balloons_url` bobs — and the landmark) and hosted at `https://media.haloarunika.com/momen/map/year-{n}/`. The V78 seed holds these URLs. Year 1 also ships inside the app so the first map works offline; other images are downloaded once and cached.
- **Rendering:** the scenery image with the path painted over it, behind a `RepaintBoundary`; stones, pins, flags and avatar are widgets on top so they stay tappable and labelled. Animations stop when off screen and are skipped under `MediaQuery.disableAnimations`.
- **Month boundaries** use the same age arithmetic as the timeline (`momen_age.dart`). Stop 0 is birth (or the last birthday), stops 1–12 are months.
- **Cover photo of a month:** the monthly photo if there is one, otherwise the earliest moment with a photo. A month with only locked moments shows a padlock and never loads the photo.
- **One view:** the map is the only view of Momen (PRD (2) R9.1); the list is Semua momen. Supersedes the earlier "Peta first, remembered choice" decision.

- **Naming in the month sheet:** stone `n` means `n` completed months, so the sheet is titled "Usia n bulan". The design's "Bulan ke-n" would clash with the timeline, where "Bulan ke-n" means `n-1` completed months.
- **Bundled art:** the app uses its own copy for the seeded year 1 addresses, so changed year 1 art needs a new address.

## Risks
- Scroll and memory with a full year of pins on a 2 GB phone: pins use the existing 512 px thumbnails with `cacheWidth`. Needs a check on a real low-end device.
- The pin file missing on this phone shows a placeholder; fetching from Drive follows the existing detail-screen path.
