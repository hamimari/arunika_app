## ADDED Requirements

### Requirement: Three backoffice roles
Backoffice users SHALL have exactly one role: `admin`, `approver` or `reviewer`. A reviewer SHALL edit drafts and submit them. An approver SHALL also publish, approve, hide, reorder and roll back content. An admin SHALL also manage users.

#### Scenario: Reviewer cannot publish
- **WHEN** a reviewer calls a publish or approve endpoint
- **THEN** the response SHALL be 403

#### Scenario: Admin can approve
- **WHEN** an admin calls an approve endpoint
- **THEN** the request SHALL succeed

### Requirement: Existing accounts migrated
The migration SHALL turn every `publisher` into `admin` and every `editor` into `reviewer`.

#### Scenario: The single existing account
- **WHEN** the migration runs on a database whose only admin user is a publisher
- **THEN** that user SHALL have role `admin`

### Requirement: Admin creates users with the default password
`POST /admin/admins` with `{email, role}` SHALL be allowed only for admins, SHALL accept role `approver` or `reviewer`, and SHALL create the user with the bcrypt hash of `ADMIN_DEFAULT_PASSWORD`. A duplicate email SHALL return 409. The new user SHALL be able to log in with that email and the default password.

#### Scenario: Create and log in
- **WHEN** an admin creates `rina@arunika.id` as reviewer
- **THEN** `POST /admin/auth/login` with that email and the default password SHALL succeed with role `reviewer`

#### Scenario: Approver cannot create users
- **WHEN** an approver calls `POST /admin/admins`
- **THEN** the response SHALL be 403

### Requirement: Role change and removal
Only admins SHALL change roles (`PATCH /admin/admins/:id/role`) or remove users (`DELETE /admin/admins/:id`, soft delete). The last admin SHALL NOT be demoted or removed. Every change SHALL be written to the admin audit log.

#### Scenario: Last admin protected
- **WHEN** the only admin tries to change their own role to approver
- **THEN** the response SHALL be 409 and the role SHALL not change

### Requirement: Users page in the backoffice
The backoffice SHALL show a "Pengguna" page to admins only, with the user list, an add form (email and role), a role change and a remove action.

#### Scenario: Hidden for reviewers
- **WHEN** a reviewer opens the backoffice
- **THEN** the "Pengguna" menu SHALL not be shown
