## MODIFIED Requirements

### Requirement: Animal categories fetched from backend
The system SHALL fetch animal categories from `GET /ar/categories` and use the same data on both the home screen "Kategori Binatang" section and the Koleksi filter. The generic `GET /categories` endpoint is the Belajar menu and SHALL NOT be used for animal categories.

#### Scenario: Categories load on home screen
- **WHEN** the home screen is opened
- **THEN** the "Kategori Binatang" section SHALL display categories fetched from `/ar/categories`

#### Scenario: Categories consistent with Koleksi
- **WHEN** a user navigates from home screen category to Koleksi
- **THEN** the same category names SHALL be present in the Koleksi dropdown filter

### Requirement: Koleksi uses dropdown for category filter
The system SHALL replace the horizontal filter chips on the Koleksi screen with a bottom-sheet style dropdown picker. The dropdown SHALL list "Semua" plus each category from the `/ar/categories` API.

#### Scenario: User opens category dropdown
- **WHEN** the user taps the category filter on the Koleksi screen
- **THEN** a bottom sheet SHALL appear with all available categories
