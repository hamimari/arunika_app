## Why
The backoffice has two content roles today, `editor` and `publisher` (V63). Any publisher can change roles, and the backoffice cannot create accounts: a new staff member has to be inserted into `admin_users` by hand. Tanya Alam needs people who write and check species entries and people who approve them, and the owner wants one account that manages everyone.

## What Changes
- **Roles become `admin`, `approver` and `reviewer`.**
  - `reviewer` edits drafts, uploads or links media, and submits content for approval (the old `editor`).
  - `approver` can do everything a reviewer can, and also publishes, approves, hides, reorders and rolls back content (the old `publisher`).
  - `admin` can do everything an approver can, and also manages backoffice users.
- **Migration:** existing `publisher` rows become `admin` (the database holds one admin account today, which becomes the admin) and existing `editor` rows become `reviewer`. The CHECK becomes `role IN ('admin','approver','reviewer')` and the default becomes `reviewer`.
- **User management (admin only):** `POST /admin/admins` with `{email, role}` creates an `approver` or `reviewer` account whose password is the default password from `ADMIN_DEFAULT_PASSWORD`. The new user logs in with that email and the default password. `PATCH /admin/admins/:id/role` and the new `DELETE /admin/admins/:id` (soft delete) become admin only. At least one admin always remains.
- Every route guarded by `publisher` is now guarded by `approver` or `admin`.
- **Backoffice:** the Roles page becomes "Pengguna": a list of users, an "Tambah pengguna" form (email + role), role change and remove, all visible to admins only. Labels change to Admin / Approver / Reviewer, and `useCanPublish` becomes "approver or admin".
- **BREAKING (backoffice API):** role values change. The backoffice and backend ship together.

## Impact
- Affected specs (new): `backoffice-roles`.
- Affected code:
  - `arunika-backend`: `db/migrations/V71__backoffice_roles.sql`, `models/admin_user.go`, `services/admin_role_service.go`, `handlers/admin_role_handler.go`, `middlewares/admin_role_middleware.go` callers in `routes/router.go`, `services/admin_auth_service.go` (role in the token or login response), tests, `openapi.yaml`.
  - `arunika-backoffice`: `src/api/auth.ts`, `src/store/authStore.ts`, `src/pages/settings/RolesPage.tsx` → `UsersPage.tsx`, the "Butuh peran Publisher" texts in Huruf and Angka, nav, Vitest.
- `add-tanya-alam` depends on this change (its migration becomes V72).
- Open question: should a new user be forced to change the default password at first login? This change does **not** force a change (the owner's request), but it is recommended. It would be a small follow-up: a `must_change_password` flag and a screen.
