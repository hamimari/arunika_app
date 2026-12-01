## Context
v1.1 orders levels by `(stage, sort_order)`. `angka_stages` holds 4 rows (name, range, ages). A child's start stage comes from `angka_child_settings.start_stage` or their age. Free access is derived in `ladder.free`: the first level of the start stage. The level endpoint (no child) treats the first level of every stage as free. v1.1 isn't released, so its API can still change without versioning.

## Goals / Non-Goals
- **Goals:** remove "Tahap" from every screen; group by recommended age; show what each level practises and what's new; a per-level free toggle owned by the backoffice.
- **Non-Goals:** parent settings (Pengaturan Angka is removed for now, D9); changing the generator, sessions scoring, stars, Kenal Angka or Tebalkan; changing number free toggles; a per-child free sample.

## Decisions

### D1. Age replaces stage
- Level content gets `age` (3, 4, 5 or 6; 6 means "6 tahun ke atas") instead of `stage`. It is versioned with the rest of the content. Old versions without `age` read `stage` and map 1→3, 2→4, 3→5, 4→6.
- **Age groups are fixed** (3, 4, 5, 6+), not a table. Their labels are app strings: "Usia 3 tahun" … "Usia 6 tahun ke atas". `angka_stages` and `/admin/angka/stages` are dropped.
- **Order:** visible levels sorted by `(age, sort_order)`. The level number shown everywhere is the 1-based position in that order.
- **Review range:** filled on save as `1 … range.min − 1` (from the level's own range, no longer the stage's). Review is allowed only when `range.min > 1`.
- **Publish validation:** `age` is 3–6.

### D2. Starting age and unlocking
- **Starting age:** the child's age clamped to 3–6; no date of birth → 3. There is no parent override (D9).
- **Starting level:** the first visible level with `age = start_age`. When that group has none, the nearest later group with levels, else the nearest earlier one (same fallback as v1.1).
- **A visible level is playable when one of these holds:**
  - its age is below the starting group ("Lebih mudah, boleh dimainkan");
  - it is the starting level;
  - the previous level *in the child's chain* is completed. The chain is the ordered levels the caller can access: for a non-subscriber, paid levels are left out of the chain (they still show, locked as Akses Premium). So with L1 free, L2 paid and L3 free, a non-subscriber's L3 opens after L1.
- **Group completed:** `complete` returns `age_group_completed: a` the first time the child completes the last level of group `a` (in their chain) and a later group has a visible level. The app shows the milestone pop-up with the group's highest `range.max`.

### D3. Per-level free toggle
- `angka_levels.is_free boolean not null default false` comes back as a row column (not versioned), like numbers. No uniqueness limit.
- `POST /admin/angka/levels/:id/set-free` and `/unset-free`, publisher only, audited (same as numbers).
- **Free means `is_free`**, everywhere: the manifest, `GET /learn/angka/levels/:id` and session start. `ladder.free` and the "first of stage" rule are removed. A level needs Akses Premium when `!is_free`.
- **Migration seed:** none. All levels start paid, and the publisher sets the free ones before release (see the tasks). This keeps "remove the existing rule" literal; nothing is free by accident.

### D4. What each level practises
- The manifest's level gets `changes`: a list of what differs from the previous visible level, from `range`, `layout`, `answer_mode` and `distractors.enabled`. The first level has `changes: []`. The admin level list returns the same `changes` against the previous draft row (one server function, `levelChanges`).
  - Each entry is `{field, from, to}`, e.g. `{"field":"layout","from":"row","to":"dice"}`.
- **App:** each level row shows three chips: "1–5", the layout icon and label, "Pilih jawaban"/"Ketik angka". When `changes` is not empty, a "Baru: pola dadu" line (the labels come from the app's layout and answer strings; a range change reads "Baru: sampai 10").
- **Backoffice:** the levels table shows `changes` as "Beda dari level sebelumnya". Row warnings (not blocking, computed in the backoffice):
  - more than one field changed;
  - `range.max` lower than the previous level's;
  - no field changed.

### D5. API changes
- **Manifest:** `age_groups: [{age, level_count, range_max}]` (only groups with visible levels), `start_age`, `start_level_id`. Levels: `age`, `is_free`, `locked`, `prerequisite_id`, `distractors`, `changes`; the app derives playability from `prerequisite_id` and progress, as before. `stages`, `start_stage`, `recommended_stage` and `tracing_enabled` are removed.
- **Settings:** the endpoints are removed (D9).
- **Report:** `age` (the current group), `level` (the current level's number) and `range` replace the stage fields; `levels_done`, `levels_total`, `stars` and `stars_max` cover the current group.
- **Complete:** `age_group_completed` replaces `stage_completed`.
- **Admin level list:** `age`, `is_free` and `changes` per level; `first_of_stage` is removed.

### D6. Migration (`V73__angka_levels_by_age.sql`)
1. In every level draft and version content: add `age` from `stage` (1→3, 2→4, 3→5, 4→6) and remove `stage`.
2. Add `angka_levels.is_free boolean not null default false`.
3. Rename `angka_sessions.stage_completed` to `age_group_completed`; drop `angka_stages`.
4. Move "Tersebar sampai 15" (draft name) to just before "Kotak sepuluh sampai 20" and renumber `sort_order`, so the age-6 ranges go 11–15, 11–15, 11–20, 11–20, 11–20. Skipped when either level isn't found. Ordering only; content untouched.

### D7. Content fixes (manual, in the backoffice, after deploy)
Not done by the migration, because they overwrite editors' choices:
- **L1 "Berjajar sampai 3":** the draft is `mixed` with distractors over 1–2. Make it `row`, 1–3, no distractors, and republish.
- **L5 "Tersebar":** changes layout and answer method at once. Use `row` so typing is the only new thing.
- **L10, L11:** range 1–10 in the age-5 group is fine; no stage label any more says "6 sampai 10".
- Set the free toggles.

### D8. App strings
Every "Tahap" string is replaced:
- header: "Disarankan untuk {child} ({age} th): mulai Level n";
- group card: "Usia n tahun · Level a–b", "Lebih mudah, boleh dimainkan", "Selesaikan Level n untuk membuka";
- report: "Sekarang di Level n (untuk usia a)";
- pop-up: "{child} sudah bisa menghitung sampai {max}!", "Level untuk usia {next} sekarang terbuka.", "Mulai Level n", "Nanti saja".
- the non-subscriber line "1 level gratis · sisanya Akses Premium" is removed: the group card shows its stars for everyone, and each level shows "Gratis" or its lock from the backoffice flag.
- level cards show only "Level n"; the admin name is for the backoffice, because a name like "Level 1" on the second level showed two numbers on one card.

### D9. Pengaturan Angka removed (for now)
- The app drops the header settings button, the parental-gate route and `AngkaSettingsScreen`.
- The backend drops `GET|PUT /children/:id/angka/settings` and stops reading `angka_child_settings`. The table stays (account deletion still clears it), so the screen can return without a migration.
- Tebalkan shows when the digit is traceable and the child's age reaches its `min_age`; the "turned off in Pengaturan Angka" note goes.

## Risks / Trade-offs
- **No free levels on day one** until a publisher toggles them. *Mitigation:* a release task; the backoffice header shows "0 level gratis" in orange.
- **Paid levels skipped in a non-subscriber's chain** let them jump to a free level later in the list. Accepted: the publisher chose to make it free.
- **v1.1 not yet archived:** this change's deltas replace v1.1 requirements, so archive v1.1 first.
