Branch `feat/backoffice-roles` in `arunika-backend` and `arunika-backoffice`, based on `cart`. Lands before `add-tanya-alam`.

## 1. Backend
- [ ] 1.1 `V71__backoffice_roles.sql`: map publisher → admin and editor → reviewer, new CHECK, default `reviewer`
- [ ] 1.2 Role constants and helpers (`CanApprove`, `IsAdmin`); replace the `publisher` guard with `approver, admin`
- [ ] 1.3 `POST /admin/admins` (admin only, approver or reviewer, default password from `ADMIN_DEFAULT_PASSWORD`, bcrypt, duplicate email → 409), `DELETE /admin/admins/:id` (soft delete), `PATCH /admin/admins/:id/role` admin only, last-admin rule, audit log
- [ ] 1.4 Startup check: refuse to create users when `ADMIN_DEFAULT_PASSWORD` is empty
- [ ] 1.5 Unit and API tests (role matrix, last admin, create then log in with the default password); `openapi.yaml`

## 2. Backoffice
- [ ] 2.1 `AdminRole = 'admin' | 'approver' | 'reviewer'`; `useCanPublish` → approver or admin; `useIsAdmin`
- [ ] 2.2 "Pengguna" page: list, add (email + role), change role, remove; hidden for non-admins
- [ ] 2.3 Rename the "Butuh peran Publisher" texts to "Butuh peran Approver"
- [ ] 2.4 Vitest; `make test-all`

## 3. Deploy
- [ ] 3.1 Set `ADMIN_DEFAULT_PASSWORD` in the deploy secret store
- [ ] 3.2 `openspec validate update-backoffice-roles --strict`
