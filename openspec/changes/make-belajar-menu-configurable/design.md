## Context
The `categories` table dates from the MVP. It has `id`, `name`, `image_url`, `hidden`, the timestamps and `is_deleted`. Its admin CRUD and its public `GET /categories` (behind JWT) still exist, but nothing consumes them. The Belajar hub (`belajar_hub_screen.dart`) builds four `_BelajarCard`s, each with an 84×84 icon tile. Angka and Huruf are already gated by the `belajar_angka` and `belajar_huruf` feature flags.

## Goals / Non-Goals
- Goals:
  - change each Belajar card's name, subtitle and icon from the backoffice;
  - turn each card on or off from the backoffice;
  - keep the change as small as possible and break nothing.
- Non-Goals:
  - editable colors or card order;
  - adding new kinds of cards from the backoffice;
  - dropping the `categories.hidden` or `dongengs.category_id` columns.

## Decisions
- **Reuse `categories` and add `key` and `description` columns, for name, subtitle and image only.** It already has name and image plus a backoffice page; `description` (TEXT, default '') holds the subtitle.
- **On/off lives only in feature flags.** One switch per card, no double switch:
  - `belajar_angka`, `belajar_huruf`: existing, fail-closed in the app;
  - `belajar_kartu_ar`, `belajar_dongeng`: new, seeded enabled, fail-open in the app (these cards exist today, so an unknown flag must not hide them).
  - The category `hidden` column is no longer used; the visibility endpoint is refused.
- **The keys are fixed: `kartu_ar`, `dongeng`, `angka`, `huruf`.** The app maps a key to its built-in card. Rows without a key, or with an unknown key, are ignored.
- **The rows are fixed.** The admin API refuses create, delete and visibility with `409 MENU_FIXED`; the backoffice hides those actions.
- **Public endpoint.** Guests see the Belajar hub, so `GET /categories` drops the JWT middleware. It returns keyed, non-deleted rows. The data is not sensitive.
- **Fallbacks.** The app caches the last successful response in `SharedPreferences`.
  - With no row (no fetch, no cache, or key missing), the card uses its built-in title, subtitle and icon. An empty name or subtitle also falls back to the built-in one.
  - An empty name falls back to the built-in title; an empty or broken image falls back to the built-in icon.
  - The image is drawn with `CachedNetworkImage` inside the existing 84×84 rounded tile, using `BoxFit.contain`.
- **Image URLs.** Backoffice uploads are disabled, so `image_url` is a pasted URL. On save, the backend applies `externalMediaProblem(url, "image")` when the URL is non-empty.
- **Legacy cleanup.** The migration clears `dongengs.category_id`, and the Dongeng form stops offering it. The column and the `category_id` field in the API response stay.

## Risks / Trade-offs
- Deleting the legacy rows in `V70` while `R__init.sql` still inserts them would bring them back. `R__init.sql` is edited in the same change.
- An older app ignores `belajar_kartu_ar` and `belajar_dongeng`, so turning them off only affects the new app.

## Migration Plan
1. Deploy the backend. `V70` runs; the four keyed rows hold the current titles and no image, and the two new flags are on, so the hub looks the same as today.
2. Deploy the backoffice. The team sets names and images.
3. Release the app. Older apps keep their hard-coded hub.

Rollback: an older backend ignores the `key` column, and an older app never calls `/categories`.

## Open Questions
- None.
