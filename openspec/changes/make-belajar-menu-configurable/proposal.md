## Why
The four cards on the Belajar hub (Kartu AR, Dongeng, Angka, Huruf) are hard-coded in the app, so changing a card's name, subtitle or icon needs an app release. The content team wants to set each card's name, subtitle and icon image from the backoffice, and to turn each card on or off.

The backoffice already has an abandoned **Content → Categories** page backed by the generic `categories` table, which already holds `name` and `image_url`. Nothing reads that table today:
- the app never calls `GET /categories`; Home and Koleksi use `/ar/categories`;
- no table has a foreign key to it;
- the only thing that points at it is the legacy `dongengs.category_id`, which the app ignores because it filters by `dongeng_category_id`.

On/off already has a home: the feature flags (`app_feature_flags`). Angka and Huruf have flags; Kartu AR and Dongeng get one each. Categories hold only name, subtitle (a new `description` column) and image, so there is exactly one switch per card.

## What Changes
**Backend (`arunika-backend`)**
- Migration `V70`:
  - add a unique, nullable `categories.key`;
  - delete the four legacy seed rows (Numbers, Shapes, Vocab, Dongeng) and remove them from `R__init.sql`;
  - insert one row per Belajar card with keys `kartu_ar`, `dongeng`, `angka`, `huruf`, with the current card titles as names and an empty image;
  - set `dongengs.category_id` to `NULL`. The column itself stays;
  - add the feature flags `belajar_kartu_ar` and `belajar_dongeng`, both enabled.
- `GET /categories` becomes public (no JWT), because guests also see the Belajar hub. It returns the non-deleted rows that have a `key`.
- Admin:
  - creating, deleting or hiding a category is refused, because the four rows are fixed and on/off lives in the feature flags;
  - an update changes only `name`, `description` and `image_url`, never `key`;
  - a non-empty `image_url` must pass the same external image URL check as Huruf and Angka media.

**Backoffice (`arunika-backoffice`)**
- The Categories page becomes **Menu Belajar**:
  - it lists the four cards with key, name, subtitle and image preview;
  - the edit form changes only the name and the image URL. Uploads stay disabled, so the image is a pasted https URL;
  - there are no Add, Delete or visibility controls. A note points to Feature Flags for turning a card on or off.
- The Dongeng form drops the legacy **"Category"** select. "Dongeng Category" and "Sub-category" are unchanged.

**App (`arunika_app`)**
- The Belajar hub reads `GET /categories` through the existing, currently unused `CategoryRepository`. The result is cached on the device like the feature flags.
- Per card:
  - the title is the row's `name`, falling back to the built-in title when it is empty or missing;
  - the icon tile shows the row's `image_url`, falling back to the built-in icon when the URL is empty or the image fails to load.
- Visibility comes only from feature flags: `belajar_kartu_ar` and `belajar_dongeng` (on unless the backend says off), `belajar_angka` and `belajar_huruf` (unchanged, off unless enabled).
- When the backend can't be reached and nothing is cached, the hub shows the cards as today.
- The card subtitle comes from the row's `description`, falling back to the built-in subtitle when empty.
- Unchanged: colors, navigation and the login prompt for Angka and Huruf.

**Specs**
- New capability `belajar-menu`.
- `animal-categories-dynamic` is corrected to name `/ar/categories`, which is what the app has used for some time, instead of `/categories`.

## Impact
- Affected specs:
  - `belajar-menu` (new);
  - `animal-categories-dynamic` (modified, documentation only, with no behavior change).
- Affected code:
  - backend: `db/migrations/V70__repurpose_categories_as_belajar_menu.sql`, `db/migrations/R__init.sql`, `models/categories.go`, `routes/router.go`, `services/admin_content_service.go`, `handlers/admin_content_handler.go`, and tests;
  - backoffice: `src/pages/content/CategoriesPage.tsx`, `src/pages/content/FairyTalesPage.tsx`, `src/components/AppLayout.tsx`, and tests;
  - app: `category_item.dart`, `category_repository.dart`, `feature_flags_notifier.dart`, `belajar_hub_screen.dart`, and tests.
- No breaking changes:
  - released apps never call `/categories` and ignore unknown flags;
  - the dongeng API still returns `category_id`, now always `null`, and the app ignores it.
