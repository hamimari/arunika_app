## 1. Backend
- [x] 1.1 Add `db/migrations/V70__repurpose_categories_as_belajar_menu.sql`:
  - add a unique, nullable `key VARCHAR(32)` to `categories`;
  - delete the legacy rows;
  - insert the `kartu_ar`, `dongeng`, `angka` and `huruf` rows with fixed UUIDs and the current card titles and subtitles (new `description` column), `image_url = ''`;
  - `UPDATE dongengs SET category_id = NULL`;
  - insert the `belajar_kartu_ar` and `belajar_dongeng` feature flags, enabled.
- [x] 1.2 Remove the legacy `categories` insert from `db/migrations/R__init.sql`.
- [x] 1.3 `models/categories.go`: add `Key *string` (`json:"key"`). `FindAll` returns non-deleted rows with `key IS NOT NULL`.
- [x] 1.4 `routes/router.go`: serve `GET /categories` without `JWTAuthMiddleware`.
- [x] 1.5 Admin service and handler:
  - refuse create, delete and visibility with `409 MENU_FIXED`;
  - update changes only `name`, `description` and `image_url`;
  - validate a non-empty `image_url` with `externalMediaProblem(url, "image")`, returning 400 with the code.
- [x] 1.6 Tests: guest read, only keyed rows, create/delete/visibility refused, key unchanged on update, bad image rejected. Run `go test ./...`.

## 2. Backoffice
- [x] 2.1 `CategoriesPage.tsx` becomes "Menu Belajar": key, name, subtitle, image preview; edit name, subtitle and image URL; no Add, Delete or visibility; note pointing to Feature Flags.
- [x] 2.2 `AppLayout.tsx`: rename the menu entry to "Menu Belajar".
- [x] 2.3 `FairyTalesPage.tsx`: remove the legacy "Category" select and its query; drop `category_id` from the null-normalising loop.
- [x] 2.4 Update affected vitest tests and the contract file. Do not run prettier.

## 3. App
- [x] 3.1 `CategoryItem`: add `key`, `description` and `imageUrl`.
- [x] 3.2 `CategoryRepository`: a `ChangeNotifier` that loads the cached menu, fetches `/categories`, caches the last success in `SharedPreferences`, and exposes `nameFor(key)` / `descriptionFor(key)` / `imageFor(key)`.
- [x] 3.3 `FeatureFlag`: add `belajarKartuAr` and `belajarDongeng` (fail-open).
- [x] 3.4 `belajar_hub_screen.dart`: gate Kartu AR and Dongeng by their flags; title, subtitle and image from the menu with built-in fallbacks; `CachedNetworkImage` in the tile with icon fallback.
- [x] 3.5 Widget tests; run `flutter analyze` and `flutter test`.

## 4. Verify
- [x] 4.1 `openspec validate make-belajar-menu-configurable --strict`.
