## ADDED Requirements
### Requirement: Per-feature admin roles
The backend SHALL store per-feature admin roles in `admin_feature_roles` (`pp_content`, `pp_moderator`), independent of the core `role` column, and `RequireAdminFeatureRole` SHALL check them against the database on every request (403 `ROLE_REQUIRED`).

#### Scenario: Demotion takes effect at once
- **WHEN** a publisher removes `pp_moderator` from an admin who has the queue open
- **THEN** that admin's next decision answers 403 `ROLE_REQUIRED`

### Requirement: Route roles
Every `/admin/pp/*` route SHALL require its role: components, bases, packs, riddles, templates and ideas need `pp_content`; holds and admin media need `pp_moderator`; stats accept either.

#### Scenario: Content admin decides a hold
- **WHEN** an admin with only `pp_content` posts a hold decision
- **THEN** the server answers 403 `ROLE_REQUIRED`

### Requirement: Granting roles
Only an admin with the core `publisher` role SHALL grant or remove feature roles (`PUT /admin/admins/{id}/feature-roles`), and every change SHALL be written to the audit log.

#### Scenario: Editor tries to grant
- **WHEN** an editor calls the grant route
- **THEN** the server answers 403 `ROLE_REQUIRED` and nothing changes
