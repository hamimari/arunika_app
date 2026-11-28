## ADDED Requirements

### Requirement: Belajar menu rows
The backend SHALL keep one `categories` row per Belajar hub card, identified by a unique `key`: `kartu_ar`, `dongeng`, `angka` or `huruf`. Each row SHALL have a `name`, a `description` (the card subtitle, possibly empty) and an `image_url` (possibly empty). Rows without a key SHALL NOT appear in the Belajar menu.

#### Scenario: Seeded menu
- **WHEN** the migration has run
- **THEN** `categories` SHALL contain exactly one row for each of `kartu_ar`, `dongeng`, `angka` and `huruf`, named after the current card titles, with the current card subtitles as `description`, each with an empty `image_url`
- **AND** no legacy rows without a key SHALL remain

#### Scenario: Legacy dongeng category cleared
- **WHEN** the migration has run
- **THEN** every `dongengs.category_id` SHALL be `NULL`

#### Scenario: Card flags seeded
- **WHEN** the migration has run
- **THEN** the feature flags `belajar_kartu_ar` and `belajar_dongeng` SHALL exist and be enabled

### Requirement: Public Belajar menu endpoint
`GET /categories` SHALL be readable without authentication. It SHALL return only non-deleted rows that have a key, each with `id`, `key`, `name`, `description` and `image_url`.

#### Scenario: Guest reads the menu
- **WHEN** a request without a token calls `GET /categories`
- **THEN** the response SHALL be 200 with the four keyed rows

### Requirement: Belajar menu administration
The admin API and the backoffice "Menu Belajar" page SHALL let an admin change a row's `name`, `description` and `image_url` only. They SHALL NOT allow creating, deleting or hiding rows, or changing a `key`. A non-empty `image_url` SHALL be an https image URL that passes the external media check.

#### Scenario: Admin sets an image
- **WHEN** an admin saves `https://media.haloarunika.com/img/huruf.png` as the `huruf` row's image
- **THEN** the row SHALL store that URL

#### Scenario: Invalid image refused
- **WHEN** an admin saves an http URL, a GitHub file page or an audio file as an image
- **THEN** the update SHALL be rejected with 400 and the problem code

#### Scenario: Create, delete and hide refused
- **WHEN** an admin calls create, delete or visibility on `/admin/content/categories`
- **THEN** the backend SHALL respond 409 `MENU_FIXED` and leave the rows unchanged

#### Scenario: Key not editable
- **WHEN** an update includes a different `key`
- **THEN** the stored `key` SHALL stay unchanged

### Requirement: Dongeng form has no legacy category
The backoffice Dongeng form SHALL NOT offer the generic "Category" field. It SHALL keep "Dongeng Category" and "Sub-category".

#### Scenario: Editing a dongeng
- **WHEN** an admin opens the Dongeng form
- **THEN** only the Dongeng Category and Sub-category selects SHALL be shown

### Requirement: Belajar hub driven by the menu
The app's Belajar hub SHALL use each card's menu row for its title, subtitle and icon image, and feature flags for visibility: `belajar_kartu_ar` and `belajar_dongeng` (enabled unless the backend says otherwise), `belajar_angka` and `belajar_huruf` (disabled unless enabled). Colors, navigation and the login prompt SHALL be unchanged. The app SHALL cache the last successful menu on the device.

#### Scenario: Custom name, subtitle and image
- **WHEN** the `kartu_ar` row has name "Kartu Ajaib", a description and an image URL
- **THEN** the Kartu AR card SHALL show "Kartu Ajaib", that subtitle and that image instead of its built-in title, subtitle and icon

#### Scenario: Image missing or broken
- **WHEN** a row's `image_url` is empty or the image fails to load
- **THEN** the card SHALL show its built-in icon

#### Scenario: Card turned off
- **WHEN** the `belajar_dongeng` flag is off
- **THEN** the Dongeng card SHALL NOT be shown

#### Scenario: Backend unreachable
- **WHEN** fetching the menu fails
- **THEN** the hub SHALL use the cached menu
- **AND** with no cache, it SHALL show the built-in titles and icons
