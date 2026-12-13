## Why
Kenal Angka is fixed at 0–20, only 0–9 and 10 can be traced, and the backoffice
cannot add a number. Admins want to add numbers as children progress, without
drawing a tracing guide for each one.

## What Changes
- The backoffice gets "Tambah angka": add any missing number from 21 to 99 as a
  draft, then fill in and publish it like the others.
- Every two-digit number is traced with the guides of its digits, side by side
  (23 = the guide of 2, then of 3). No new guide is drawn or stored.
- The backend sends these two parts for 11–99, as it already does for 10.
- Tracing progress is saved per number, so 12 and 21 each have their own ✓ and
  tracing one of them ticks nothing else.
- "n dari N rapi" counts every traceable number, not only the ten digits.
- Kenal Angka shows every published number, not only 0–10.

## Not in this change
- Counting-game levels stay within 1–20 (the picture layouts fit at most 20).
- No three-digit numbers, so 100 is not included.
- Each number still needs its own name, sound and object in the backoffice.
- No removing numbers; hiding one already works.

## Impact
- Specs: `angka-content-api`, `angka-backoffice`, `belajar-angka-screen`
- Backend (`arunika-backend`): migration widening `angka_numbers.value` and the
  traced value in `angka_tracing_progress` to 0–99, a create endpoint, `openapi.yaml`, the manifest, number card and tracing
  completion in `services/angka_service.go`
- Backoffice (`arunika-backoffice`): Kenal Angka tab and number drawer
- App: the ✓ rule and progress count, the vendored `openapi.yaml`
- Builds on the side-by-side canvas (`feat/angka-ten-side-by-side`)
