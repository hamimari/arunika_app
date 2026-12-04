## 1. Backend (`arunika-backend`)
- [ ] 1.1 Migration `V76__create_berburu_huruf.sql`: `bh_words`, `bh_hunts`, `bh_checks`, `bh_kamus`, `bh_letter_stats`, `bh_hunt_quota`, `bh_missing_labels`, `bh_pack_meta`; `bh_enabled` flag off; starter words; drop `letters.is_free`
- [ ] 1.2 Models `models/bh.go`; remove `Letter.IsFree`
- [ ] 1.3 `BhService`: pack + ETag, quota/offline token, hunt start (mission letter, level gate), check record (kamus, quota, missing labels, stats), report, kamus get/sync/export gate, report "bukan itu"
- [ ] 1.4 `VisionClassifier` (`none`, `anthropic`) and server check with candidate constraint and per-child rate limits; image kept in memory only
- [ ] 1.5 Mastery recompute per check + nightly job in `main.go`
- [ ] 1.6 `BhAdminService`: words list/create/update/import CSV with validation, pack bump, audit; quality summary
- [ ] 1.7 Handlers, routes, registry wiring, `openapi.yaml`
- [ ] 1.8 Free basic letters: remove access check, `set-free`/`unset-free`, keep manifest fields
- [ ] 1.9 Account deletion of `bh_*` rows
- [ ] 1.10 Tests: unit (token, mastery, csv, candidates), API (quota, gates, checks, pack ETag, admin), update Huruf free-letter tests; `gofmt`, `go vet`, `make test-fast`

## 2. Backoffice (`arunika-backoffice`)
- [ ] 2.1 `src/api/bh.ts`
- [ ] 2.2 `BankKataPage` (A–Z filter, table, side editor, audio/picture upload, CSV import, new word)
- [ ] 2.3 `MutuPage` (period tabs, tiles, confusions, missing words, rules)
- [ ] 2.4 Menu group "Berburu Huruf", routes in `App.tsx`
- [ ] 2.5 Remove free-letter chip/toggle from Huruf list/editor
- [ ] 2.6 Tests with `axios-mock-adapter`; lint, typecheck, test

## 3. App (`arunika_app`)
- [ ] 3.1 Dependencies (`camera`, `google_mlkit_image_labeling`, `google_mlkit_face_detection`, `image`, `pdf`), permissions
- [ ] 3.2 `bh_enabled` flag (fail-closed); API paths; DI
- [ ] 3.3 Data layer: API client, models, pack store (ETag), Kamus store, sync queue, quota token cache
- [ ] 3.4 Recognition: label mapper, device labeller, face blur + resize, `CheckBloc` pipeline with server and picker fallback
- [ ] 3.5 Screens: Misi, Kamera, Benar (spelling timeline), Bukan itu, picker, Susun, Kamus, Laporan (parental gate), Paywall sheet
- [ ] 3.6 Huruf hub redesign (mission card, Kamus strip, free continue card, dots); remove letter locks
- [ ] 3.7 Tests: bloc tests for every `CheckBloc` transition incl. offline and quota; label mapper; spell timeline; Susun; hub widget test; `flutter analyze`, `flutter test`

## 4. Wrap-up
- [ ] 4.1 `openspec validate add-berburu-huruf --strict`
- [ ] 4.2 Commit on `feat/berburu-huruf` in each repo
