## 1. Backend
- [x] 1.1 `V73__angka_levels_by_age.sql` (design D6).
- [x] 1.2 `models/angka.go`: level `Age` (reading legacy `stage`), `IsFree` on the row; remove `AngkaStage`.
- [x] 1.3 Ladder: order by `(age, sort_order)`, starting age and level, chain without inaccessible levels, `is_free` access; remove `ladder.free` and the first-of-stage rule (D2, D3).
- [x] 1.4 Manifest `age_groups`, `start_age`, `start_level_id`, level `age`, `is_free`, `changes` (D4, D5); report and `age_group_completed`; remove the settings endpoints (D9).
- [x] 1.5 Admin: `set-free` / `unset-free` for levels (publisher, audited); `age` validation and review range from the level's range; remove the stage endpoints.
- [x] 1.6 `openapi.yaml`, router; tests in `tests/api/angka_test.go` (free toggle, chain skipping paid levels, age start, group completion). `go build`, `go vet`, `gofmt`, `go test ./...`.

## 2. App
- [x] 2.1 Models, API and repository for the new manifest, report and complete fields; remove the settings API; copy the contract.
- [x] 2.2 Belajar Angka screen: age group cards, level chips and "Baru: …", free tag from `is_free`.
- [x] 2.3 Remove Pengaturan Angka (button, route, screen); Tebalkan by min age only; milestone pop-up; Laporan Angka wording.
- [x] 2.4 Replace every "Tahap" string (D8); tests; `flutter analyze`, `flutter test`.

## 3. Backoffice
- [x] 3.1 `api/angka.ts`: `age`, `is_free`, level set/unset-free; remove stages.
- [x] 3.2 LevelsTab: grouped by age, Gratis/Berbayar switch per level, "Beda dari level sebelumnya" and warnings; remove "Atur tahap".
- [x] 3.3 Level editor: "Usia disarankan" (3–6 tahun ke atas) instead of Tahap; free note points at the list toggle.
- [x] 3.4 Vitest, `tsc`, `eslint`. Do not run prettier.

## 4. Release
- [x] 4.1 `openspec validate update-angka-levels-by-age --strict`.
- [ ] 4.2 After deploy: set the free levels, then the content fixes in design D7.
