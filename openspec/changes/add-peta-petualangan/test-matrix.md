# Test matrix — Peta Petualangan

Repos: **BE** = `arunika-backend` (Go), **BO** = `arunika-backoffice` (Vitest), **APP** = `arunika_app` (flutter_test). Test names are the Go test function / Dart `test`/`group` name / Vitest `describe` name to create. Path prefixes: BE api tests `tests/api/`, db `tests/db/`, security `tests/security/pp_test.go`, domain `petualangan/`; APP `test/features/peta_petualangan/` unless a path is given; BO `src/test/`.

## 1. Shared fixtures (identical bytes in BE and APP)
| File | BE (canonical) | APP copy | Used by |
|---|---|---|---|
| `validator_fixtures.json` | `petualangan/testdata/` | `test/fixtures/pp/` | `petualangan/validate_test.go` · `domain/hunt_validator_fixtures_test.dart` |
| `clue_filter_fixtures.json` | `petualangan/testdata/` | `test/fixtures/pp/` | `filter_test.go` · `domain/clue_filter_fixtures_test.dart` |
| `doc_fixtures.json` | `petualangan/testdata/` | `test/fixtures/pp/` | `doc_test.go` · `domain/doc_validator_fixtures_test.dart` |
| `svg_fixtures.json` | `petualangan/testdata/` | `test/fixtures/pp/` | `svgcheck_test.go` · `domain/svg_allow_list_test.dart` |
| `merge_fixtures.json` | `petualangan/testdata/` | `test/fixtures/pp/` | (BE: pinned only) · `domain/map_merge_test.dart` |
| `clue_filter_words.json` | `petualangan/clue_filter_words.json` (`go:embed`) | `assets/pp/clue_filter_words.json` (bundled) | filter in both |

**Keeping them identical:** the backend is the source. `scripts/pp-fixture-hashes.sh` (BE) prints SHA-256 per file; both `petualangan/fixtures_pin_test.go` (`ppFixtureSHA256`) and `test/features/peta_petualangan/fixtures_pin_test.dart` (`ppFixtureSha256`) hold the same map and fail when a file differs. To change a fixture: edit in BE, run the script, update the BE pin map, run `scripts/sync-pp-fixtures.sh` in the app (copies from `../arunika-backend/petualangan/`), update the APP pin map. Both PRs must land together.

## 2. Fixture formats and the 60 validator cases
Validator case: `{"name": "unsafe_diag_kompor", "doc": MapDoc, "pack": {"<id>": {"layer","w","h","is_path","unsafe","blocking","rotatable","links_layer"}}, "hunt": {"clues": [Clue(in) + "has_voice": bool], "checklist": Checklist}, "limits": {"max_clues": 3|10}, "mode": "save"|"ready", "expected": {"problems": [Problem], "warnings": [Warning], "normalized": [{"position","anchor_item","room_id","crosses_door"}]}}`.
Filter case: `{"name","text","expected":["PHONE",…]}`. Doc case: `{"name","doc","pack","expected":[{"path","code"}]}` (empty = valid). SVG case: `{"name","svg","max_bytes","expected": null | "reason"}`. Merge case: `{"name","base","local","server","expected"}`.

Validator cases (60), by category — each a named case:
| Category | # | Case names |
|---|---|---|
| Count and positions | 8 | `ok_2_plus_treasure`, `too_few_1`, `too_many_11`, `free_4_premium_required`, `premium_10_ok`, `treasure_missing`, `treasure_not_last`, `positions_gap` |
| Kind | 2 | `kind_kartu_rejected`, `kind_alam_rejected` |
| Bounds and layer | 4 | `x_out_of_bounds`, `y_negative`, `unknown_layer`, `luar_on_inside_only_map` |
| Unsafe items | 12 | `kompor_on_cell`, `kompor_orthogonal`, `kompor_diagonal`, `kompor_two_away_ok`, `kolam_2x1_edge`, `tangga_1x2_rot90`, `tangga_1x2_rot0`, `bak_mandi_rot270`, `unsafe_other_layer_ok`, `two_unsafe_first_reported`, `unsafe_and_blocked_both`, `hidden_unsafe_component_still_unsafe` |
| Unsafe paths | 6 | `jalan_raya_horizontal_near`, `jalan_raya_diagonal_raster`, `jalan_raya_endpoint`, `jalan_raya_two_away_ok`, `jalan_setapak_safe`, `path_steep_octant` |
| Unsafe rooms | 6 | `room_dapur`, `room_kamar_mandi`, `room_balkon`, `room_renamed_pojok_baca_still_unsafe`, `room_named_wc_kind_lainnya`, `room_kamar_ok` |
| Blocking | 4 | `under_lemari`, `under_kulkas`, `next_to_lemari_ok`, `lemari_rot90_footprint` |
| Doors | 8 | `cross_once_door_front`, `cross_twice_back_in`, `two_layers_no_door`, `two_doors_first_chosen`, `single_layer_no_door_ok`, `door_wrong_client_value_overwritten`, `first_clue_no_door`, `treasure_crosses_door` |
| Duplicates and empty | 3 | `duplicate_cell`, `empty_clue`, `voice_only_ok` |
| Checklist and mode | 3 | `ready_checklist_incomplete`, `save_mode_ignores_checklist`, `ready_all_ok` |
| Normalisation and warnings | 4 | `anchor_nearest_tie_area_then_id`, `anchor_none_beyond_2`, `room_first_containing`, `text_flagged_warning_only` |

## 3. Requirement → tests
| ID | BE | BO | APP |
|---|---|---|---|
| R1.1 | `TestPpMapCreateFromTemplate`, `TestPpMapCreateIdempotent`, `TestPpMapCreateWithDocOffline` | — | `pp_baru_page_test: creates map with default name`, `map_sync_test: offline create posts doc` |
| R1.2 | — | — | `pp_gambar_page_test: layer switch shows counts` |
| R1.3 | — | — | `pp_gambar_page_test: tapping house opens inside layer` |
| R1.4 | `doc_fixtures: door_*` | — | `map_canvas_test: door label on inside layer` |
| R1.5 | `doc_fixtures: room_name_too_long` | — | `map_editor_cubit_test: rename room keeps kind`; validator `room_renamed_pojok_baca_still_unsafe` |
| R1.6 | `doc_fixtures: second_layer_added_with_door` | — | `map_editor_cubit_test: add layer creates door` |
| R2.1 | `doc_fixtures: by_missing`, `by_name_rejected` | — | `map_editor_cubit_test: new item gets current turn` |
| R2.2 | — | — | `pp_gambar_page_test: prompt text after placement`, `pp_tts_test: no voice falls back to text` |
| R2.3 | — | — | `pp_gambar_page_test: tabs per layer and component filtering` |
| R2.4 | `doc_fixtures: rot_on_non_rotatable`, `footprint_out_of_grid` | — | `map_editor_cubit_test: snap to nearest free cell`, `rotate swaps footprint`, `drag moves` |
| R2.5 | `doc_fixtures: path_too_many_points` | — | `map_editor_cubit_test: rdp simplify`, `connect snap within 1 cell` |
| R2.6 | — | — | `map_editor_cubit_test: undo 50 steps`, `last item highlighted` |
| R2.7 | — | — | `pp_gambar_page_test: unsafe placement shows hatching and toast` |
| R2.8 | `TestPpMapSaveIfMatch`, `TestPpMapRevConflictReturnsServer` | — | `map_sync_test: autosave debounce`, `409 merge retry once`, `second 409 stays dirty`, `pp_db_test` |
| R2.9 | `TestPpPackLatest`, `TestPpPublishPackZip` | `PpKomponenPage: publish` | `pack_cache_test: installs newer pack`, `hidden component still renders` |
| R2.10 | `doc_fixtures: strokes_limits` | — | `map_editor_cubit_test: colour stroke and undo` |
| R3.1 | `TestGateRequiredOnEveryGatedRoute` | — | `pp_buat_hunt_page_test: gate before editor`, `role_swap_no_record_test` |
| R3.2 | validator `room_first_containing` | — | `hunt_editor_cubit_test: list shows DALAM · ROOM` |
| R3.3 | validator count cases | — | `hunt_editor_cubit_test: last pin is treasure` |
| R3.4 | `TestPpRiddlesByComponentAndAge`; validator `anchor_*` | — | `hunt_editor_cubit_test: suggests 3 riddles for anchor` |
| R3.5 | `TestPpVoiceUploadOk`, `TestPpVoiceRejectsMp4`, `TestPpVoiceTooLong` | — | `hunt_editor_cubit_test: record 30 s auto-stop`, `typed clue read by tts` |
| R3.6 | validator door cases | — | `clue_test: door prefix added unless starts with Sekarang` |
| R3.7 | validator unsafe/blocking/room cases | — | `hunt_editor_cubit_test: refuses pin near kompor with reason` |
| R3.8 | `TestPpReadyChecklistIncomplete` | — | `pp_buat_hunt_page_test: ready disabled until 4 ticks` |
| R3.9 | `TestPpIdeasLocked` | `PpKontenPage: idea steps` | `idea_apply_test` (ring order, skip missing, treasure last) |
| R4.1 | — | — | `play_semantics_test: no future clue`, `map_canvas_test: play mode receives no hidden pins` |
| R4.2 | — | — | `pp_main_page_test: layer label and auto switch` |
| R4.3 | — | — | `play_machine_test: move entered only on crosses_door`, `pp_main_page_test: door banner text` |
| R4.4 | — | — | `pp_main_page_test: Dengar plays voice`, `Bantuan gambar 160 px`, `text ≥ 20 sp` |
| R4.5 | — | — | `play_machine_test: Belum returns to clue`, `pp_main_page_test: no "salah" text` |
| R4.6 | — | — | `pp_main_page_test: 3D toggle keeps inputs` |
| R4.7 | — | — | `pp_main_page_test: "2 dari 4 ditemukan"` |
| R4.8 | `TestPpFinishIdempotentTrophy` | — | `pp_harta_page_test: buttons and sticker`, `play_cubit_test: finish queued offline` |
| R4.9 | — | — | `play_cubit_test: resume after kill same day`, `restart next day`, `move resumes as banner` |
| R4.10 | — | — | `hunt_repository_test: downloads voices and riddle audio`, `pp_main_page_test: plays offline` |
| R5.1 | `TestPpSharingNeedsGate` | — | `pp_bagikan_page_test: shared and never-shared lists` |
| R5.2 | `TestPpSnapshotNicknameOff` (sanitize_test too) | — | `pp_bagikan_page_test: nickname switch text` |
| R5.3 | `TestPpCodeFormatAndExpiry`, `TestPpMaxFiveFamilies`, `TestPpNewCodeInvalidatesOld` | — | `share_cubit_test: new code` |
| R5.4 | `TestPpDirectSendAccept`, `TestPpLinkCreatedOnApprove`, `TestPpLinkDeleteBothSides` | — | `share_cubit_test: send to linked family` |
| R5.5 | `TestPpLookupPreviewThenJoin`, `TestPpApproveDecline` | — | `join_cubit_test: lookup, label, waiting, approved`, `pp_gabung_page_test` |
| R5.6 | `TestPpShareExpiryJob`, `TestPpSnapshotAfterRevoke410` | — | `share_store_test: offline expiry purge`, `410 purge` |
| R5.7 | `TestPpShareHeldPhone`, `TestPpShareVoiceUnreviewed`, filter fixtures | `PpBerbagiPage: queue` | `clue_filter_fixtures_test`, `share_cubit_test: pre-check reasons` |
| R5.8 | `TestPpGuestCannotUseOwnerRoutes` | — | `received_read_only_test` |
| R6.1 | `TestPpMigrationSeeds` (db) | `PpKomponenPage: tabs and 32 tiles` | — |
| R6.2 | `TestAdminPpComponentUpdate` | `PpKomponenPage: panel toggles incl. Menghalangi` | — |
| R6.3 | `TestCheckSVG_Fixtures`, `TestAdminPpSvgUploadReasons` | `PpKomponenPage: upload rejected reason`, `ComponentPreview` | `svg_allow_list_test` |
| R6.4 | `TestPpPublishPackZip`, `TestPpPackNeverRemovesComponent` | `PpKomponenPage: validate then publish` | `pack_cache_test` |
| R6.5 | `TestAdminPpTemplatesValidateDoc`, `TestAdminPpIdeas` | `PpKontenPage: three tabs and drawers` | — |
| R6.6 | `TestAdminPpRiddleLiveNeedsVoice`, `TestPpMigrationRiddleCheck` (db) | `PpKontenPage: Perlu suara tag` | — |
| R6.7 | `TestAdminPpStatsCountsOnly`, `TestAdminPpHoldDecide` | `PpBerbagiPage: KPIs and decisions` | — |
| R6.8 | `TestAdminPpUnsafeImpact`, `TestPpPublishUnsafeMarksNeedsReview` | `PpKomponenPage: unsafe impact and confirm` | `pp_buat_hunt_page_test: Pindahkan titik ini` |
| D1 | — | — | `belajar_peta_card_test: title and subtitle` |
| D2 | `doc_fixtures: by_values` | — | `map_editor_cubit_test: turn colours` |
| D3 | `TestPpDocFixtures` | — | `doc_validator_fixtures_test` |
| D4 | `TestPpPublishPackZip` | — | `svg_cache_test` |
| D5 | validator `kind_*` | — | `hunt_editor_cubit_test: only riddle kind` |
| D6 | `TestPpSharingFlagOff`, `TestPpLookupUniformErrors` | — | `pp_beranda_page_test: sharing hidden when flag off` |
| D7 | validator fixtures (60) | — | `hunt_validator_fixtures_test` (60) |
| D8 | — | — | `tilt_view_test: matrix values`, `pp_main_page_test: 3D toggle` |
| D9 / Limits | `TestPpFreeMapLimit`, `TestPpFreeClueLimit`, `TestPpPremiumTemplateLocked`, `TestPpDowngradeKeepsContent` | — | `pp_baru_page_test: Sekolah locked`, `no_paywall_on_child_screens_test` |
| Privacy | `TestPpDocRejectsUrlFields`, `TestPpNoPIIInLogs`, `TestPpSnapshotSanitised` | `ComponentPreview` (no child data shown) | `share_store_test`, `role_swap_no_record_test` |
| Gate | `TestGate*` (B5.3), `TestGateRequiredOnEveryGatedRoute` | — | `server_parent_gate_test` |
| Roles | `TestAdminPpRoutesNeedFeatureRole` | `PpMenu: items by role`, `RolesPage: feature roles` | — |
| Account deletion | `TestAccountDeletionRemovesPp`, `TestPpBlobJobDeletes` | — | `pp_wipe_test` |
| Flags | `TestPpFlagOffAllRoutes` | — | `feature_flags_notifier_test: pp flags fail closed` |
| Merge | — | — | `map_merge_test` (fixtures + properties), `map_sync_test` (two phones simulated: two stores against a fake server) |
| Pack round-trip | `TestPpPackRoundTrip` (publish v1, hide a component, publish v2; v1 map doc still validates against v2 manifest; zip hashes match) | — | `pack_cache_test: round trip v1→v2 renders hidden component` |
| Play SM | — | — | `play_machine_test` (all transitions), `play_cubit_test` (resume after kill, cross-door) |

## 4. Security controls → tests (design.md S1–S20)
| # | BE | BO | APP |
|---|---|---|---|
| S1 IDOR | `TestPpIDOR_AllRoutes` (table over every `/pp/*` route: B's token on A's ids → 404, DB unchanged) | — | — |
| S2 Brute force | `TestPpCodeLockAfter10Failures`, `TestPpLookupPerIPLimit`, `TestPpLookupRedisDownFailsClosed` | — | `join_cubit_test: locked message` |
| S3 Enumeration | `TestPpLookupUniformErrors` (identical status/body for 6 cases) | — | — |
| S4 Gate bypass | `TestGateRequiredOnEveryGatedRoute`, `TestGateTokenOtherUserRejected`, `TestGateTokenOtherSessionRejected`, `TestGateTokenExpired`, `TestGateLockAfter10Wrong`, `TestGateRedisDownFailsClosed` | — | `server_parent_gate_test: retry once on 403` |
| S5 Snapshot | `TestPpSnapshotAccessMatrix` (owner, requested, declined, approved, left, stranger × active/ended/revoked), `TestPpSnapshotSanitised`, `TestPpSnapshotAfterRevoke410`, `TestPpSnapshotHasNoOwnerIds` | — | `share_store_test: ciphertext on disk`, `purge on 410` |
| S6 Voice | `TestPpMediaTokenExpires`, `TestPpMediaWrongPrefix404`, `TestPpShareEndDeletesVoices`, `TestPpHuntDeleteQueuesVoice` | — | `hunt_repository_test: voices removed with hunt` |
| S7 Mass assignment | `TestPpUnknownFieldRejected`, `TestPpServerFieldsIgnored` | — | — |
| S8 SVG | `TestCheckSVG_Fixtures` (script, foreignObject, onload, onclick on g, external href, xlink:href http, data: URI, url(http) in fill, style url(), DOCTYPE, ENTITY billion laughs, PI, CDATA, no viewBox, oversize, depth 21, 2001 elements, valid samples) | `ComponentPreview: img only` | `svg_allow_list_test` (same fixtures) |
| S9 Zip | — | — | `pack_cache_test`: `zip_slip`, `absolute_path`, `backslash`, `dir_entry`, `too_many_entries`, `entry_too_big`, `zip_bomb_total`, `hash_mismatch`, `svg_hash_mismatch`, `duplicate_name`, `bad_svg_rejected_pack` |
| S10 Voice upload | `TestPpVoiceRejectsMp4`, `TestPpVoiceTooLong`, `TestPpVoiceTooLarge413`, `TestPpVoiceKeyServerGenerated`, `TestPpVoiceRateLimit` | — | — |
| S11 JSON limits | `TestPpDocTooLarge413`, `TestPpDocTooDeep`, `TestPpDocLimits`, `TestPpHuntBodyTooLarge` | — | `doc_validator_fixtures_test` |
| S12 SQLi | `TestPpSQLInjectionStrings` | — | — |
| S13 Roles | `TestAdminPpRoutesNeedFeatureRole`, `TestAdminPpModeratorCannotPublish`, `TestAdminPpContentCannotDecideHolds`, `TestAdminFeatureRoleGrantNeedsPublisher` | `PpMenu` | — |
| S14 Rate limits | `TestPpRateLimits` (subtest per limited route in api-contract) | — | — |
| S15 PII logs | `TestPpNoPIIInLogs` (captures `slog` default handler during create/lookup/join/hold/voice flows; asserts code, label, nickname, clue text absent) | — | — |
| S16 Deletion | `TestAccountDeletionRemovesPp`, `TestPpBlobJobDeletes`, `TestPpGuestOfDeletedOwner404` | — | `pp_wipe_test` |
| S17 Child privacy | `TestPpDocRejectsUrlFields`, `TestPpSnapshotNicknameOff` | — | `play_semantics_test`, `role_swap_no_record_test`, `no_paywall_on_child_screens_test`, `manifest_permissions_test` (no new camera/location permission) |
| S18 Moderation bypass | `TestPpHeldShareHasNoCode`, `TestPpActivateAfterLastHold`, `TestPpCodeRouteRefusesPendingReview` | — | — |
| S19 Flag bypass | `TestPpSharingFlagOff`, `TestPpFlagOffAllRoutes` | — | — |
| S20 Replay | `TestPpCreateIdempotent` (maps, hunts, plays) | — | `play_queue_test: retries are idempotent` |

## 5. Clue filter fixture coverage (minimum set)
PHONE: `0812-3456-7890`, `081234567890`, `+62 812 3456 7890`, `62 812-3456-7890`, `(021) 555-1234`, `021 5551234`, `WA 0812 3456`, `telp 5551234`, `hitung 1 2 3 4 5 6 7` (accepted false positive). Not PHONE: `3 langkah`, `jam 10`.
ADDRESS: `Jl. Melati no. 12`, `Jalan Mawar 5`, `Gg. Kenanga 3`, `Perum Griya Blok C2 no 7`, `RT 03 RW 05`, `kode pos 40115`, `jalan 3 langkah` (accepted false positive). Not ADDRESS: `jalan-jalan ke taman`, `nomor satu`.
UNSAFE_PLACE: `di bawah tangga`, `anak tangga`, `dekat kompor`, `kolam ikan`, `jalan raya`, `KAMAR MANDI`, `di garasi`. `kolamnya`, `tanggamu` (suffixes). Not: `tetangga`, `jalanan`, `kompornya` is a hit (suffix) but `kompori` is not.
RUDE: list entries, leet (`4nj1ng` style), spaced letters, repeated letters; not: substrings inside longer clean words.
