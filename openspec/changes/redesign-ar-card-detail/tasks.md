## 0. Before starting
- [x] 0.1 Proposal approved; ships with 3.1.0, migration V76

## 1. Done before approval
- [x] 1.1 Sound badge on collection cards, with test
- [x] 1.2 Dongeng auto page turn, with tests

## 2. Backend (`arunika-backend`, branch from `master`)
- [x] 2.1 Tests first: validation limits, URL scheme, admin auth, response shape, list order
- [x] 2.2 Migration adding the six columns
- [x] 2.3 Model, validation, admin create/update (include new columns in the update `Select`), list `ORDER BY`
- [x] 2.4 `openapi.yaml`: card fields and request limits
- [x] 2.5 `make test-all` (or the repo's PR checks) passes

## 3. Backoffice (`arunika-backoffice`, after 2.4)
- [x] 3.1 Tests first: add/remove/reorder facts, limits, edit keeps values, 400 shown
- [x] 3.2 Form fields and facts list in `ArCardsPage`, reusing `AssetField` (URL mode) for audio
- [x] 3.3 Sync the contract copy; tests, lint, build and bundle size pass

## 4. App (`arunika_app`, after 2.4; can run beside 3)
- [x] 4.1 Model: parse new fields with safe defaults; sync `test/contract/openapi.yaml`
- [x] 4.2 Widget tests for every `ar-card-detail` and `ar-sound-playback` scenario
- [x] 4.3 Stage, header with category pill, fact card, AR button (v4A; replaces the v3 sheet)
- [x] 4.4 One speaker that plays the fact recordings in order
- [x] 4.5 Favourite store
- [x] 4.6 Add `flutter_svg` and the designer's icons under `assets/icons`
- [x] 4.7 `flutter analyze`, tests and coverage ratchet pass

## 5. Verify
- [ ] 5.1 Run backend, backoffice and app together; fill one card and compare with the v4A images
- [ ] 5.2 Check on a real phone: fact card, audio, small screen, large text
- [x] 5.3 Security review of the diff

## 6. Content (people)
- [ ] 6.1 Write facts (lead sentence first) per card and record them; host on
      `media.haloarunika.com`
