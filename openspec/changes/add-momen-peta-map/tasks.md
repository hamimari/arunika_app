## 0. Artwork
- [x] 0.1 Generate year 1 and 2 map images and upload to R2 `assets/momen/map/`; public URLs checked
## 1. Backend
- [x] 1.1 Failing tests: `map_theme` accepted and validated by admin content CRUD; returned by `GET /momen/content`; event `month` 0–96 or null
- [x] 1.2 Edit V78: type check, seed year 1 and 2 themes with their image URLs, event months; validation, content response, `openapi.yaml`
## 2. Backoffice
- [x] 2.1 Sync the contract; failing tests for the tab and the event month field
- [x] 2.2 "Tema peta" tab, editor with preview, one live theme per year shown clearly
- [x] 2.3 `npm test`, lint, build
## 3. App
- [x] 3.1 Sync the contract; content model and defaults for themes and event months
- [x] 3.2 `YearMap` builder and `MomentMapCubit` (tests: birthday and leap year, 0/1/10 moments, locked, hidden events)
- [x] 3.3 Map painter and layout, stones, pins, flags, avatar, year switcher, scroll to current stone
- [x] 3.4 Month sheet with photos, nearest measurement, chart link, add moment dated in that month
- [x] 3.5 `Linimasa | Peta` switch, Peta first, remembered choice
- [x] 3.6 Reduce motion and TalkBack labels and order
- [ ] 3.7 `make test-all` (done), then check against boards 10 and 11 on the emulator (not done: only a test-rendered image of the map was compared)
