## Decisions

### Guides are composed, never stored
The backend builds `parts` from the published guides of the two digits each
time it serves a number. Fixing the guide of 2 therefore fixes 2, 12, 20–29 and
so on. Tolerance, age and feedback come from the first digit, as for 10 today.
Drawing a guide for a two-digit number stays rejected (`DIGITS_ONLY`).

### Progress is per number
`angka_tracing_progress.digit` widens to 0–99 and holds the number traced (the
column and the `:digit` path segment keep their names, so nothing is renamed).
The app records 12 once, after both parts, instead of recording 1 and 2. A
number may be recorded when the caller can open that number and it is traceable.

Today the ✓ on 10 comes from the records of 1 and 0. The migration adds a record
for 10 to every child who has both, so no ✓ disappears.

### Separate limits
`angkaMaxNumber` (20) also limits level ranges and count audio for levels. It
stays. Kenal Angka numbers get their own limit, 99.

## Compatibility
The response shape does not change. Released app versions trace 11–99 one digit
at a time as soon as the backend is deployed, but record the two digits, so they
tick the digits and not the number. Per-number ✓ needs the new app.

## Risks
- The Kenal Angka speaker counts every open number aloud, about 0.8 s each, so
  with many numbers it gets long. Left as is; capping it can be a later change.
- The next free migration number must be checked at implementation time, since
  other branches add migrations too.
