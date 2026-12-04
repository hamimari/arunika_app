## ADDED Requirements
### Requirement: All Basic Letters Are Free
Every published, visible Belajar Huruf letter SHALL be open to every signed-in user without Akses Premium; the free-letter setting no longer exists.

#### Scenario: Non-premium user opens any letter
- **WHEN** a user without a subscription calls `GET /learn/huruf/letters/:id` for any visible letter
- **THEN** the content is returned with 200

#### Scenario: Manifest for older apps
- **WHEN** any user fetches the manifest
- **THEN** every letter has `is_free: true` and `locked: false`

#### Scenario: Removed admin route
- **WHEN** an admin calls `POST /admin/huruf/letters/:id/set-free`
- **THEN** the route answers 404
