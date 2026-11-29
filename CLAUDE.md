<!-- OPENSPEC:START -->
# OpenSpec Instructions

These instructions are for AI assistants working in this project.

Always open `@/openspec/AGENTS.md` when the request:
- Mentions planning or proposals (words like proposal, spec, change, plan)
- Introduces new capabilities, breaking changes, architecture shifts, or big performance/security work
- Sounds ambiguous and you need the authoritative spec before coding

Use `@/openspec/AGENTS.md` to learn:
- How to create and apply change proposals
- Spec format and conventions
- Project structure and guidelines

Keep this managed block so 'openspec update' can refresh the instructions.

<!-- OPENSPEC:END -->

# Arunika app — instructions for AI assistants

Flutter (Android first, iOS later) · GoRouter · flutter_bloc · Dio · ar_flutter_plugin_2.
Backend is `../arunika-backend` (Go), admin is `../arunika-backoffice` (React). Read
`docs/design-system.md` and `docs/ui-rules.md` before building UI; do not guess the theme.

## Commands

```bash
make deps          # flutter pub get
make analyze       # flutter analyze --no-fatal-infos
make test-fast     # flutter test
make test-all      # analyze + tests with coverage + ratchet (what a PR runs)
```

If `flutter` is not installed in the working environment (cloud sessions usually
lack it), write the code and tests anyway, say clearly in the PR that they were
not run locally, and rely on the PR workflow (`.github/workflows/pr.yml`) to run
analyze and tests. Read the CI result and fix failures.

## Layout and conventions

- `lib/presentation/screens/<feature>/` screens · `lib/presentation/widgets`,
  `navigation` · `lib/data/{api,models,repositories}` · `lib/services` · `lib/di`.
- `test/` mirrors `lib/`. API paths are checked by `test/contract/` against the
  vendored `openapi.yaml` (refreshed by `sync-openapi.yml`), so a new endpoint
  needs a backend `openapi.yaml` entry first.
- UI language is Indonesian. Cream `#FBF6F0` background, primary orange `#C8581A`,
  Poppins (max weight 700), buttons 52–56 px, tap targets at least 44 px. Never show a
  child a bare "salah"; reframe wrong answers kindly. Children never see paywalls
  or purchases.
- Child privacy: no child accounts, photos stay on device by default, any server copy
  is deleted within 24 h with faces blurred first.
- Keep `coverage-baseline.json` from dropping.

## Workflow

New capabilities, schema or API changes go through OpenSpec (`openspec/AGENTS.md`):
write the proposal and stop for approval before implementing. Bug fixes and tests
for existing behaviour skip the proposal. Branch from `master`, never push to
`master`, open a PR, do not merge it.
