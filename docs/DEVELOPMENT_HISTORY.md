# Development History — RADZONE

## Project Milestones

### 2026-10-21: Project Reorientation & IP Compliance
- **Decision**: Pivot from "original IP inspired by Fallout 2" to "RADZONE" — faithful mobile adaptation of original Fallout 2
- **SPECIAL Rename**: All 7 SPECIAL attributes renamed to avoid IP issues (Strength→Might, Perception→Awareness, Endurance→Vigor, Charisma→Presence, Intelligence→Intellect, Agility→Dexterity, Luck→Fortune)
- **Files Updated**: 11 files across character_system, combat_system, game_manager, inventory, item_definition, dialogue_manager, combat_hud, tests
- **Verification**: All 27 Godot headless tests PASS

### 2026-10-23: Save Migration System
- **Feature**: Save schema versioning (v1→v2) with SPECIAL attribute migration
- **Implementation**: `_migrate_save_data()`, `_migrate_v1_to_v2()` in game_manager.gd
- **Properties**: Idempotent, deterministic precedence, preserves all non-SPECIAL data
- **Tests Added**: 4 migration tests in Stage C suite — ALL PASS

### 2026-10-26: Data Foundation Complete (WS-2)
- **Weapon Data**: 24 weapons across 7 classes (MELEE, PISTOL, SMG, SHOTGUN, RIFLE, HEAVY, ENERGY)
- **Ammo Data**: 23 ammo types across 6 classes (STANDARD, JHP, AP, INCENDIARY, MICROFUSION, SMALL_ENERGY)
- **Armor Data**: 18 pieces (12 body, 6 head) with per-damage-type DT/DR
- **Healing/Chems/Utility**: 6+6+9 items
- **ItemDatabase**: Loads all 6 JSON files, 87 items validated, zero warnings

### 2026-10-28: Combat DT/DR & Ammo System (WS-2)
- **Damage Formula**: Full Fallout 2 DT/DR implementation with ammo modifiers
- **Ammo Modifiers Verified**: JHP (1.5× dmg, 1.5× DT), AP (0.75× dmg, 0.4× DT), Standard (1.0×)
- **Called Shots**: 8 body parts with effects (stun, disarm, cripple, knockdown, blind)
- **Damage Types**: 7 types with per-type DT/DR (NORMAL, LASER, FIRE, PLASMA, ELECTRICAL, EMP, EXPLOSIVE)
- **Tests**: 17 combat damage cases — ALL PASS

### 2026-10-30: Combat Integration & Mobile UX (WS-3)
- **Cover System**: 5 cover levels (NONE/LIGHT/MEDIUM/HEAVY/BLOCKED) with accuracy penalties
- **Combat UI**: CalledShotPanel, CoverIndicator, TargetPanel, CombatHUD with touch-friendly controls
- **Combat Effects**: Muzzle flash, projectiles, impacts, critical hits, death animations, screen shake
- **Character Visual**: Paperdoll layered system (base, armor, helmet, weapon) with Z-index
- **CombatHUD Fix**: Removed return type hints preventing script binding in Godot 4.7.2

### 2026-11-01: Quest System & Android Runtime (WS-3)
- **Quest Manager**: 3 branching quests (Find Vault, Merchant Woes, Lost Caravan) with 3 paths each
- **Quest States**: AVAILABLE, ACTIVE, COMPLETED, FAILED with EventBus integration
- **Stage E.8 Android**: x86_64 export template built from Godot 4.7.2 source (73MB libgodot_android.so)
- **APK**: stage_e8_final_opt.apk (41.2MB) — installs and runs on emulator
- **Rendering**: Host GPU (-gpu host) resolves GLES3 uniform limit (Intel Arc translation)
- **Device Tests**: 32/32 PASS on Android emulator, touch interactions verified

### 2026-11-09: GitHub Integration & Project Recovery
- **Repository**: https://github.com/rf24kja/RADZONE connected as origin
- **Initial Publication**: Commit 16a893b — baseline project with .gitignore, docs, source code
- **Documentation Suite**: README.md, AGENTS.md, PROJECT_MANDATE.md, RECOVERY_GUIDE.md, PROJECT_STATE.md, NEXT_ACTIONS.md
- **Git LFS Migration**: Large binaries (.so, .apk) moved to LFS — force push ea7cb64
- **Recovery Validation**: Fresh clone → Godot 4.7.2 opens without parse errors
- **Release Build**: Manual apksigner workaround — Fallout2_Reborn_Mobile_Release_signed.apk (124MB) verified

### 2026-11-09: XP Progression Fidelity Fix
- **Bug Found**: `xp_for_level()` used linear formula `level * 1000` instead of Fallout 2 cumulative quadratic
- **Fix**: Changed to `1000 * level * (level - 1) / 2` matching original Fallout 2
- **Verification**: Comprehensive test suite `test_xp_progression.gd` — ALL PASS
  - Levels 1-25 exact XP thresholds verified
  - Boundary values (exact threshold, just below) verified
  - Edge cases (negative XP, zero XP) verified
  - Simulated level-up sequence 1→10 verified
  - Save/load compatibility verified
- **Evidence**: REA analysis confirms Fallout 2 uses cumulative XP curve

---

## Key Technical Decisions

| Date | Decision | Rationale |
|------|----------|-----------|
| 2026-10-21 | SPECIAL rename for original IP | Avoid Bethesda IP claims; mechanical equivalence preserved |
| 2026-10-23 | Save versioning with migration | Enable schema evolution without breaking player saves |
| 2026-10-28 | Per-damage-type DT/DR | Match Fallout 2's granular armor system (7 damage types) |
| 2026-10-30 | Cover system as enhancement | Fallout 2 had no cover; mobile UX benefits from tactical positioning |
| 2026-11-01 | Host GPU for Android emulator | Resolves GLES3 GL_MAX_FRAGMENT_UNIFORM_VECTORS=261 limit |
| 2026-11-09 | Git LFS for large binaries | Keep repo cloneable (<100MB), preserve build artifacts in history |
| 2026-11-09 | Manual apksigner for release | Godot 4.7.2 export preset keystore loading bug workaround |

---

## Test History

| Date | Suite | Tests | Pass | Fail | Notes |
|------|-------|-------|------|------|-------|
| 2026-10-26 | Stage B | 11 | 11 | 0 | Core systems |
| 2026-10-26 | Stage C | 16 | 16 | 0 | Combat, items, character |
| 2026-10-26 | Save Migration | 4 | 4 | 0 | v1→v2 migration |
| 2026-10-26 | Combat Damage | 17 | 17 | 0 | DT/DR, ammo, called shots |
| 2026-10-30 | Stage B+C | 32 | 32 | 0 | Full vertical slice |
| 2026-11-01 | Android Device | 32 | 32 | 0 | Emulator runtime |
| 2026-11-09 | XP Progression | 41 | 41 | 0 | Levels 1-25, boundaries, level-ups, save/load |

---

## Known Issues & Blockers

### P0 - Critical
- **Release Keystore in Godot Export**: Godot 4.7.2 fails to load release keystore from export_presets.cfg despite valid JKS file. Workaround: manual `apksigner` after export.
- **Git LFS Force Push Required**: History rewrite needed for large files; collaborators must re-clone.

### P1 - High
- **Combat AP Costs Unverified**: Weapon AP costs need REA extraction from Fallout 2 protos
- **Critical Hit Tables Missing**: Fallout 2 critical tables by weapon/body part not extracted
- **World Map Travel Not Implemented**: Core Fallout 2 system missing

### P2 - Medium
- **NPC Schedules/AI Not Implemented**: Day/night, faction behavior, companions
- **Reputation/Faction System Not Implemented**: Town and global reputation
- **Animation System**: CharacterVisual uses placeholder sprites (795 frames each, pipeline works but not production quality)

---

## Repository State

| Metric | Value |
|--------|-------|
| Remote | https://github.com/rf24kja/RADZONE |
| Default Branch | master |
| Latest Commit | 4be19cf (docs: update project documentation) |
| LFS Tracked | *.apk, *.so |
| Large Files | custom_template_fixed_decoded/libgodot_android.so (73MB), builds/*.apk (37-124MB) |
| Recovery Tested | ✅ Fresh clone opens in Godot 4.7.2 |

---

*Last Updated: 2026-11-09 — XP progression fidelity verified, documentation published to GitHub*
---

### 2026-11-17: RADZONE Inventory Icon Integration (branch `feature/inventory-radzone-icons`)

**Feature**: 7 gameplay items now render real RADZONE artwork in the inventory grid
(`combat_knife`, `combat_shotgun`, `hunting_rifle`, `gas_mask`, `lockpick_set`,
`laser_pistol`, `pump_shotgun`). `icon_path` values point directly at the PNGs under
`art/production/...`; no copies were made, so each art object keeps one file and its
provenance. Previously all 86 `icon_path` values pointed at the non-existent
`res://assets/ui/icons/` directory and the grid rendered only blue placeholder squares.

**Mapping discipline**: only items matching the artwork by name *and* by visual content
were mapped. Ambiguous crops (`pistol`, `medkit`, `stim_injector`, `wrench`,
`pistol_ammo`, `shotgun_shells`, `heavy_revolver`, `compact_submachine_gun`,
`scavenged_medicine_bottles`, `patched_leather_coat`, `helmet_with_goggles`) were left
unmapped and recorded as gaps rather than guessed.

**Three real defects found and fixed**

1. `.tscn` theme overrides used method-call syntax (`add_theme_color_override(...)`).
   Godot 4 serializes them as `theme_override_*` properties; the method-call form is not
   a valid property line and the loader silently swallows it plus the following
   `[node ...]` header. `scenes/ui/inventory_ui.tscn` lost 8 of 17 nodes at load,
   `scenes/ui/dialogue_ui.tscn` lost 2 of 6, `scenes/ui/main_menu.tscn` lost 2 of 12.
   Rewrote 77 lines across 6 scenes. Regression test:
   `scripts/tests/test_scene_parse_integrity.gd`.
2. `anchors_preset` is inert at load time (`Control.set_anchors_preset()` is a runtime
   method), so `InventoryPanel` was 0x0 and `ScrollContainer` had height 0 with
   `clip=true` — the grid was laid out but clipped away. Materialised explicit
   `anchor_*` on all 12 nodes of `scenes/ui/inventory_ui.tscn` from the encoded offsets.
   Same defect class remains in 8 other scenes (64 nodes) — recorded as an open task.
3. `TextureButton` ignored `custom_minimum_size` because `ignore_texture_size` defaults
   to `false`; icons rendered at native resolution (up to 900x226) and overflowed the
   72x72 cell. Set `btn.ignore_texture_size = true` in `scripts/ui/inventory_ui.gd`.

Also fixed the stack amount label, which was anchored bottom-right and then given
positive offsets (relative to the anchor) so it landed outside the button; now uses
`set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 4)`.

**Evidence**: `artifacts/qa/inventory_radzone/inventory_radzone_icons.png`,
`inventory_radzone_details.png`, `README.md` (real in-game captures, Godot 4.7.2
non-headless, 1280x720). Capture driver `scripts/art/inventory_radzone_review_capture.gd`,
preview scene `scenes/art_preview/inventory_radzone_review.tscn`.

**Verification**: `test_inventory_icons.gd` 7/7 PASS; `test_scene_parse_integrity.gd`
19 scenes MISMATCH=0; `test_radzone_scene_integration.gd` ALL PASS;
`test_critical_fidelity.gd`, `tests/test_ap_fidelity.gd`, `test_dtdr_fidelity.gd`,
`test_special_fidelity.gd`, `test_xp_progression.gd` ALL TESTS PASSED;
`tests/test_asset_uniqueness_guard.py` 6 OK; `tests/test_art_visual_duplicate_gate.py`
3 OK; `scripts/test_combat_damage.py`, `scripts/test_item_database.py` ALL TESTS PASSED.

**Status**: draft art only — all RADZONE PNGs remain `staged_unapproved` /
`published_draft_asset`; nothing is `production_approved`. Not Android-validated.

### 2026-11-21: RADZONE UI Anchor Materialization (branch `fix/ui-anchor-presets`, PR #38)

**Feature**: Materialized inert `anchors_preset` into explicit `anchor_left/top/right/bottom` on 47 nodes across 8 UI scenes, fixing controls that rendered at 0×0 or drifted off-screen on mobile. Also fixed 26 root-relative parent paths in `combat_hud.tscn`/`quest_log.tscn` and added `unique_name_in_owner=true` to 15 named nodes in `called_shot_panel.tscn`.

**Scenes fixed**:
- `scenes/ui/called_shot_panel.tscn` (16 anchors + 15 unique_name_in_owner)
- `scenes/ui/combat_hud.tscn` (10 anchors + 15 parent path fixes)
- `scenes/ui/combat_ui.tscn` (8 anchors)
- `scenes/ui/dialogue_ui.tscn` (4 anchors)
- `scenes/ui/quest_log.tscn` (3 anchors + 11 parent path fixes)
- `scenes/world/test_map.tscn` (4 anchors)
- `scenes/entities/npc.tscn` (1 anchor)
- `scenes/entities/world_item.tscn` (1 anchor)

`main_menu.tscn` verified clean — no inert anchors.

**Derivation rule**: for each (off_a, off_b) anchor pair, try 4 candidates `(0,0),(0,1),(1,0),(1,1)`; reject those giving non-positive extent; maximize score where each negative offset maps to `anchor=1`; all-zero offsets → `(0,0,1,1)`. Verified on all 44 non-degenerate cases.

**New regression test**: `scripts/tests/test_ui_layout_integrity.gd` — source-based `.tscn` parsing (avoids pre-existing `.gd` script parse errors in combat_hud/quest_log). Verifies all `anchors_preset!=0` nodes have `anchor_*` materialized and called_shot_panel `%Name` lookup resolves.

**Verification**: `test_ui_layout_integrity.gd` — SCENES=19, CHECKS=72, FAILURES=0, RESULT: ALL PASS, exit 0. `test_scene_parse_integrity.gd` — SCENES_CHECKED=19 MISMATCH=0, exit 0.

**Pre-existing unrelated defects** (not in scope A-2): `quest_log.gd:36` calls `_select_quest()` which is not defined; `quest_log_entry.tscn` is missing; `combat_hud.gd:42` type mismatch RichTextLabel→Label.

**PR**: https://github.com/rf24kja/RADZONE/pull/38 — `fix/ui-anchor-presets` (head `c6afd2fd04c8ba43a108cb4b859b741871ac0cbd`, base `master`), 9 files, state OPEN. Merge pending owner review.

**Status**: draft art only — all RADZONE PNGs remain `staged_unapproved` / `published_draft_asset`; nothing is `production_approved`. Not Android-validated.

### 2026-11-24: Release 1.0 Integration Branch + APK
- **Branch**: `release/1.0-integration` from master `5629508`, ff-merged `fix/ui-anchor-presets` `93f2c81`; pushed no-force.
- **Fidelity fixes (commit `d5370f6`)**: HP formula `(Lv-1)` in `character_system.gd`; GDScript 4.7 String/int comparison type-guards in `combat_system.gd`; symmetric `get_save_data()`; test `_new()` initialization. 13 tests ALL GREEN, 0 SCRIPT ERROR/FAIL.
- **Save/load QA (commit `092b1ce`)**: new `scripts/tests/test_save_load_roundtrip.gd` — 21 checks ALL PASS (save/load slot 9, v1→v2 SPECIAL migration, cleanup).
- **APK**: `Fallout2_Reborn_Mobile_Release_1.0.apk` (185 MB), SHA256 `61cca9564075d3cd00ffdc3c6e382804c305106a5530b3f8d814444680bb23ab`, apksigner v2+v3 verified, 4 ABIs. Manual apksigner workaround (Godot 4.7.2 keystore bug). No device → runtime pending.
- **Report**: `docs/RELEASE_1.0_INTEGRATION_REPORT.md`. PRs #36/#38 + Wave13 not merged (owner).


### 2026-11-24: Campaign Engine, Original Data Importer, Mobile Joystick (m01690)
- **Original data**: located local GOG `Fallout2\` install; decoded DAT directory format; extracted master.dat/critter.dat/patch000.dat into gitignored `.local/` (licensed, never published). `.local/` added to `.gitignore`.
- **Importer**: `tools/fallout2_import/` (6 files) — dat_reader/msg_parser/pro_parser/map_parser/import_all/README. `import_all.py --verify` → OK: 492 items, 483 critters, 113 quests, 80 locations, 171 maps, 801 dialogues. Output in `.local/generated/`.
- **Campaign engine**: `scripts/campaign/` (9 files) + `scenes/campaign/campaign_root.tscn` + `test_campaign_engine.gd` (53 checks PASS) — location graph, travel events, quests/dialogues registration, defensive JSON adapter with graceful degradation.
- **Mobile controls**: `scripts/ui/mobile_controls.gd` + `scenes/ui/mobile_controls.tscn` + joystick branch in `player.gd` + instancing in `test_map.tscn`. `test_mobile_controls.gd` 54 checks PASS.
- **Bug fixes**: Godot 4 `JSON.parse_string` API in `quest_manager.gd` + `save_system.gd`.
- **Verification**: 12 Godot + 9 Python + importer + boot ALL GREEN, 0 SCRIPT ERROR/FAIL.
- **Status**: campaign engine built but not wired into playable loop; no real playthrough/Android runtime; no APK rebuild yet. PR #39 open.

### 2026-11-24: Playable Campaign Scene + On-Device QA (m01690)
- **Root cause of gray screen**: campaign_root.tscn had no visual nodes; location_scene.gd never instantiated; world_map._current_id unset.
- **Fix `dd16b2a`**: campaign_root.gd renders LocationScene + real Player at arroyo, wires mobile controls and exit travel; location_scene.gd gets get_player_spawn()/get_map_size() and immediate free(); new test_campaign_playable_scene.gd (14/14 PASS).
- **Godot 4.7 API bugs**: Camera2D.current not assignable (use make_current), @onready sprite type mismatch, deferred queue_free renaming.
- **Verification**: 13 Godot tests all PASS, 0 SCRIPT ERROR; desktop viewport capture confirms rendered scene (exits, joystick, buttons).
- **Android**: re-signed x86_64 debug APK, on-device logcat confirms full scene tree + Player + 0 SCRIPT ERROR; screenshots gray due to SwiftShader shader uniform limit (emulator GPU), not game logic. Retrying with -gpu host.
- **Status**: PR #39 open at dd16b2a, not merged; Android visual verification pending GPU backend.

### 2026-11-24: Full Playthrough + Release APK Rebuild (m01690)
- **19-step test** `scripts/tests/test_full_playthrough.gd`: 19/19 PASS, 0 FAIL, 0 SCRIPT ERROR, exit 0. Real assertions across launch/new_game/location/movement/NPC/dialogue/quest/combat/XP/level/inventory/travel/save/restart/load/world-restore; 2 honest SKIPs (character creation — no scene/API; trade — no vendor/barter API).
- **Production fix** in `scripts/entities/player.gd`: JSON roundtrip turned `position` into a String → `SCRIPT ERROR` on `global_position` assignment; added `_coerce_position()` + `_is_zero_position()`.
- **Commit `0dd3c45`** (3 files, +381/−3) pushed to `release/1.0-integration`.
- **Release APK** rebuilt and signed: `builds/android/Fallout2_Reborn_Mobile_Release_1.0.apk`, 185570034 B, SHA256 `ec8d10c9b8ac7a9cef7c27341a0b275dd2d4c36dd8af7a0399af499a4c437f8b`, zipalign + manual apksigner (CN=Fallout 2 Reborn, v2+v3). On-device boot verified: 0 SCRIPT ERROR / 0 crash; ADB screencap black is an emulator GPU capture limitation (same code visually confirmed via desktop capture + debug APK).
- **Docs**: `docs/RELEASE_1.0_INTEGRATION_REPORT.md` APK section updated with new SHA256 and on-device results.
- **Status**: PR #39 open, not merged.

### 2026-11-25: Character Creation (m01691, Phase 1)
- **Commit `9897e08`**: full new-game creation — `scripts/systems/character_creation.gd`, `scripts/ui/character_creation_ui.gd`, `scenes/ui/character_creation_ui.tscn`, `scripts/tests/test_character_creation.gd`; integration in `main_menu.gd`, `game_manager.gd`, `character_system.gd`, playthrough step 3, fidelity matrix docs.
- **Rules**: 7 original-IP SPECIAL stats, 5+5 points (1..10), ≤2 optional traits, exactly 3 tag skills, verified vanilla skill/derived formulas and per-level SP; new game clears inventory/equipment/caps.
- **Verification**: creation 12/12 PASS, playthrough 19/19 PASS (step 3 now real), derived-stat fidelity 72/72 PASS, all exit 0, no SCRIPT ERROR.
- **Blocker recorded**: age modifiers unconfirmed from available sources; age stored/displayed only, no invented coefficients.
- **Next**: trade/barter Phase 2, then APK rebuild and PR #39 update; PR still open, not merged.

### 2026-11-25: Barter/Trade + Final Verification (m01691, Phase 2)
- **Commit `64830b4`**: `feat(trade): implement full barter with merchants and vanilla pricing` — 11 files, +1614/−5; new `scripts/systems/trade_system.gd`, `scripts/ui/trade_ui.gd`, `scenes/ui/trade_ui.tscn`, `scripts/tests/test_trade.gd`; autoload + EventBus signals; merchant NPC in `scenes/world/test_map.tscn`; `merchants` save/load; playthrough step 14 is now a real buy/sell.
- **Pricing**: buy uses verified vanilla `_barter_compute_value()` including `(160+npcBarter)/(160+playerBarter)*2*rawCost`, reaction modifier, Master Trader −25, clamp and `int()` truncation; sell = raw item value. Both operations are atomic with rollback and keep `Inventory.caps` and `GameManager.player_data["caps"]` synchronised; no duplication or negative balances.
- **Visual QA bug found and fixed**: desktop render of `scenes/ui/trade_ui.tscn` showed empty item panes because `MerchantPane`/`PlayerPane` had offsets but default top-left anchors, making their `ScrollContainer` size (0,0). Added `anchors_preset = 15` and full-rect anchors to both panes; re-verified `test_ui_layout_integrity.gd` CHECKS=80 FAILURES=0 and desktop capture shows populated item rows.
- **Verification**: trade 15/15 PASS; character creation 12/12 PASS; playthrough 19/19 PASS (`STEP 14 trade: PASS buy price=202 sell price=40 caps=488`); UI layout integrity 80 checks PASS; fidelity 72/72 PASS; Python item database/combat tests ALL PASS, pytest 9 passed/8 Pillow warnings. Zero assertion failures; only pre-existing non-fatal RID/resource warnings remain.
- **APK**: rebuilt AFTER the UI-anchor fix and signed `builds/android/Fallout2_Reborn_Mobile_Release_Final.apk` (185,661,660 B, SHA256 `9E7ECF6C3922874C33595A61CA54FCFE021A227CF762DF941BADD9A272AE0D65`), apksigner v2+v3 OK, cert SHA-256 `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`, package `com.example.wastelandrpgprototype`, versionName 1.0.0/code 1, ABIs arm64-v8a/armeabi-v7a/x86/x86_64. Installed and launched on `emulator-5554` (`pidof` 2605, correct launcher activity `com.godot.game.GodotAppLauncher`) with 0 SCRIPT ERROR/FATAL; ADB screencap uniformly black, so Android visual verification is NOT claimed. Desktop render of new screens is separate, gitignored evidence (trade SC size 544x332, 1397 colors, stddev 22.326).
- **Blocker unchanged**: exact age-related SPECIAL modifiers still require the missing licensed age module; no coefficients invented.
- **Status**: PR #39 remains OPEN, not merged; no force push; untracked user files preserved.

### 2026-11-28: Fallout 2 Fidelity Corrections (m01692)
- **Audit source**: full fallout2-ce source tree. Both delegated executors hit `Free usage limit reached. Connect a provider or subscribe...`; primary agent completed the remaining code and QA directly.
- **Character rules**: all 16 vanilla traits added. Shared `CharacterCreationRules.derive_stats()` now used by creation, runtime CharacterSystem and GameManager. Fixed HP/level `2+EN/2`, AC=AG (Kamikaze base-only), healing `max(1,EN/3)`, crit=LK, carry `25+25*ST` with Small Frame on base Might, melee `max(1,ST-5)`, skill cap 300. SP/level corrected to `5+2*effective INT+Educated*2+Skilled*5-Gifted*5`, clamp 0..99. Perk progression 3 (+1 Skilled), 37-rank cap, Master Trader added with level 12 / Barter 75 / INT 7 and skill gate.
- **Combat hooks (minimal, no rewrite)**: One Handed ToHit modifier, Fast Shot aimed-shot/AP, derived crit chance, Jinxed 50% miss->critical failure, Bloody Mess visual flag.
- **Barter**: dialogue `barter_mod` and reaction modifier split using vanilla reaction thresholds; party-best Barter includes player at index 0 plus visible companions; removed non-vanilla `max(1,...)`; NPC exports and trade UI now apply modifiers; real `set_barter_mod` consequence/action path added. Save wrapper persists both modifiers with legacy compatibility.
- **Verification**: 16 Godot scripts EXIT=0, zero assertion failures; special fidelity 81/81, creation 13/13, trade 19/19, playthrough 19/19, save/load 21 checks, campaign 53 checks, UI 67/82 checks; Python ALL TESTS PASSED x2, pytest 9 passed (8 Pillow warnings). Only the pre-existing 6 non-fatal engine notices remain (RID leak, absolute get_node, resources in use).
- **Unresolved**: exact age modifiers (licensed source missing), Sex Appeal effect, full critical/called-shot tables. APK not rebuilt for m01692; existing signed APK remains the m01691 build.
- **Git**: explicit file commits on `release/1.0-integration`, ordinary push, PR #39 description updated, PR remains OPEN. Untracked user files preserved.

## m01693 (2026-12-10) — Fallout 2 vanilla fidelity closure

- Age ограничен 16–35 (character_editor.cc), старые сейвы клампятся при загрузке; age-модификаторов SPECIAL в источниках нет.
- Finesse: добавлен ванильный штраф `DR += 30` (combat.cc:4540-4542) в не-bypass ветке урона; Jinxed переведён на player-selected семантику (combat.cc:3856-3862).
- `data/critical_hits.json` полностью регенерирован из combat.cc: 19 kill-типов, player-таблица, critical-failure 7×5. Called shots используют ванильные hit-location penalties и AP; legacy-эффекты некритических попаданий помечены как не-ванильные.
- Реализована минимальная хим-система (Inventory): использование, длительность, зависимость, withdrawal, save/load; коэффициенты Chem Reliant/Resistant теперь потребляются реальным кодом (item.cc:2623/2822/3056).
- Sex Appeal: числовой эффект не подтверждён (BLOCKED). Bloody Mess: visual-only флаг (PARTIAL).
- UI-тест усилен инстанцированием: 1085 проверок, PASS=1068 FAIL=0 SKIP=17; исправлены CoverSystem type, called-shot кнопки, combat_hud типы лейблов, пути quest_log.
- Регрессия: 17 Godot-тестов EXIT=0, Python ALL TESTS PASSED + pytest 9 passed. Собран и подписан новый APK m01693 (SHA256 в PROJECT_STATE.md).


## m01694 (2026-12-12) — Mobile UI closure

- Добавлены пауза (`pause_menu`), настройки (`options_menu` + `game_settings`, `user://settings.cfg`), карта (`map_overlay`), доступ к журналу заданий из паузы; Options в главном меню теперь открывает настройки.
- Android back / ui_cancel открывает паузу вместо выхода; удалён debug-мусор из главного меню.
- GameManager инстанцирует настоящую CombatUI-сцену в бою и скрывает её вне боя (исправлен bool-or runtime error).
- Новый `test_pause_options.gd` (71), UI layout 1167 проверок (PASS 1150, FAIL 0, SKIP 17), mobile controls 54, playthrough 19/19; Python зелёный.
- APK m01694 пересобран и подписан. Android: install/launch/logcat ОК; визуальный QA не подтверждён (Vulkan present error 5 на llvmpipe; GLES shader link failed).


## m01695 (2026-12-12)

- 2026-12-12: `TRAIT_ORDER` расширен с 10 до 16 Traits (`scripts/ui/character_creation_ui.gd`).
- 2026-12-12: Локальные лицензионные JSON упакованы в APK через gitignored `licensed_data/generated/` + `include_filter`; загрузчик получил `PACKAGED_GENERATED_PATH`. Данные не коммитятся.
- 2026-12-12: Собран `Fallout2_Reborn_Mobile_Release_m01695.apk` (185 823 860 B, SHA256 `2A48F45B...C81`), установлен и запущен на эмуляторе; визуальный QA по-прежнему не подтверждён.

- 2026-12-12: Исправлен package name Android: Godot-3 ключ `android/package` заменён на `package/unique_name`/`package/name`; APK теперь `asia.go24.wastelandprototype`.
- 2026-12-12: Пересобран `Fallout2_Reborn_Mobile_Release_AndroidPackageFix.apk` (185 819 607 B, SHA256 `113C01F2…4EED`), установлен на эмулятор; visual QA недостижим (Vulkan present error 5).

- 2026-12-12: Сгенерированы 4 WAV-SFX и иконки приложения (icon.png/foreground/background); добавлен autoload `AudioManager` с автокликом на BaseButton и выстрелом в бою; тест `test_audio_manager.gd` 16/16.

- 2026-12-12: Ребрендинг в RADZONE (`asia.go24.radzone`), исключение лицензионных данных из всех пресетов экспорта, конвертер ACM → WAV (1361 звук) и подключение оригинальных SFX в `AudioManager`.

- 2026-12-12: Issue #7 (часть): видимое оружие/броня в CharacterVisual (маппинг предметов, кадры направлений, hand-якоря), ремонт legacy SpriteFrames (25 оружий, 4 armor tier), тест `tests/test_character_visual.gd` 121/121; полная регрессия зелёная.

- 2026-12-12: NPC appearance variety (issue #7): appearance_seed, tint-палитра, масштаб; тест `tests/test_npc_visual_variety.gd` 37/37.

- 2026-12-12: Пиксельная проверка якорей оружия: bbox оружия пересекается с телом для всех 8 направлений; offsets подтверждены как правдоподобные, но не утверждены визуально (Android QA заблокирован).

- 2026-12-12: Реализована радиационная система (`RadiationSystem`: уровни, штрафы, END-бросок) и интеграция с CharacterSystem (`add_radiation`/`heal_radiation`/`is_radiation_fatal`); stub `reduce_rad` в инвентаре подключён; тест `test_radiation` 44/44.

- 2026-12-12: Реализован death flow: `GameManager.check_player_death`/`apply_player_damage`, `DeathScreen`, `radiation_changed`; тест `test_player_death.gd` 18/18; в репозиторий зафиксирован global class cache с `RadiationSystem`.

- 2026-12-12: Игрок регистрируется как combatant в `GameManager.start_combat`; `CombatSystem` пишет урон по игроку в `player_data.hp` и запускает death flow; тест `test_player_combat.gd` 11/11.

- 2026-12-12: `GameManager.build_combat_weapon()` маппит данные оружия в поля `CombatSystem` (skill, crit_chance, DamageType enum, патроны); тест `test_player_combat.gd` 18/18.

- 2026-12-12: Атака NPC из мира: NPC в группе `npcs` с `build_combatant()`, Attack вне боя запускает бой с ближайшим NPC (100 px), победа удаляет NPC; `test_player_combat.gd` 29/29.

- 2026-12-12: Кнопка Attack в бою без выбранной цели атакует ближайшего врага (`_find_nearest_enemy`); `start_combat` даёт каждому участнику `position`; `test_player_combat.gd` 32/32.

- 2026-12-13: Боеприпасы в бою (расход патрона на выстрел, блок пустого магазина, перезарядка из инвентаря игрока); починены Python-тесты (sf_headless, combat_damage); 24 Godot-теста и 6 Python-файлов зелёные.

- 2026-12-13: Безоружный бой (кулачный fallback для игрока и NPC) и гарантированный конец хода ИИ, чтобы безоружный NPC не стопорил бой; player combat 44/44.

- 2026-12-13: Burst-огонь реально стреляет очередью: каждый раунд с отдельным броском и уроном, патроны списываются по загруженным; player combat 48/48.

- 2026-12-13: Предметы в бою: лечение/химикаты через инвентарь с тратой AP, кнопка Use Item открывает инвентарь; player combat 51/51.
- 2026-12-13: NPC-инвентарь в бою: перезарядка NPC из своего инвентаря, лут с побеждённых (предметы, патроны, оружие) через боевые награды, защита от повторной выдачи; npc.gd combat_inventory/combat_weapon_item, build_combat_weapon item_id; player combat 56/56.
- 2026-12-13: Экран level-up: очки навыков и выбор перков через CharacterSystem, GameManager-хук; level-up UI 15/15.
- 2026-12-13: Пункт Level Up в пауза-меню: экран очков доступен в любой момент, LevelUpUI работает поверх паузы; level-up UI 19/19.
- 2026-12-14: Android APK пересобран и подписан; mobile-рендерер переключён на gl_compatibility (Vulkan present error 5 на эмуляторе); проверено отображение меню и CharacterCreationUI на Android.
- 2026-12-14: Бэклог сверен с фактическим состоянием: Android-QA строки (M4-5, M5-4, M5a-2, M5c-4, I7-4, R-1) обновлены после GL-фикса, закрыты C-7, M2-7, M5b-3, M4-7, D-3; исправлена ошибочная причина чёрного screencap.

- 2026-12-14: Криттер-прототипы из DAT вскрыты и подключены к бою. `scripts/tools/dat_extract.py` — читатель DAT v1 (big-endian, дерево `name_len/name/flags/offset/size`, флаг `0x40000000` = каталог) с `--list`/`--extract`; `scripts/tools/proto_parser.py` — парсер critter .pro (pid 0x00, message_id 0x04, SPECIAL 0x30..0x48, hp 0x4c, ap 0x50, ac 0x54, bonus_stats 0xbc[35], skills 0x148[18] как базовые очки, body_type 0x190, damage_type 0x19c — опционален, 2 файла по 412 байт без него); `scripts/tools/gen_critter_protos.py` → `licensed_data/generated/critter_protos.json` (gitignored): 483 прототипа из `master.dat`, имена из `critters.json` (0 без имени), 0 расхождений по hp=15+ST+2*EN, ap=5+AG/2, ac=AG, carry_weight=25+25*ST, sequence=2*PE, healing_rate=max(1,EN/3), critical_chance=LK, melee_damage=max(1,ST-5). Рантайм: `scripts/campaign/critter_proto_loader.gd` (`CritterProtoLoader`, fail-soft, индексы по pid/msg_id/name) и `npc.gd::build_combatant()` — при наличии прототипа подменяет hp/ap/ac/SPECIAL/навыки, иначе прежние export-фолбэки; тест `tests/test_critter_proto_loader.gd` 45/45, регрессии `test_player_combat` 56/56 и `test_npc_visual_variety` 37/37.
- 2026-12-14: Экран персонажа (клавиша C в оригинале): `scripts/ui/character_sheet_ui.gd` показывает имя, уровень, XP, HP/AP, радиацию/яд, 7 SPECIAL, 18 навыков с отметкой tag, traits, ранги перков и karma/reputation (если есть в данных); открывается кнопкой Character в пауза-меню через `game_manager.gd::_show_character_sheet_ui()`; экран только читает `character_data` и ничего не меняет; `tests/test_character_sheet.gd` 18/18.
- 2026-12-14: Quick-equip из инвентаря. item_definition.gd::equipment_slot_name() — enum EquipmentSlot → имя слота; item_database.gd исправил устаревший маппинг (WEAPON_RANGED_*, ARMOR_HELMET) из-за которого все оружия парсились как WEAPON_MELEE; inventory.gd::can_equip сравнивает имена, добавлены get_equipped_weapon()/get_equipped_armor(); game_manager.gd::build_player_combatant() реально собирает weapon/armor из надетого; combat_hud.gd/combat_ui.gd читают канонические слоты; inventory_ui.gd — кнопка Equip/Unequip, «E»-метки, pick_equip_slot(). Тест 	ests/test_inventory_equipment.gd 23/23, вся Godot-регрессия зелёная.
- 2026-12-14: Сравнение предметов в инвентаре. inventory_ui.gd::build_comparison_text(selected, equipped) показывает разницу урона/AP/дальности/DR/DT с надетым; ArmorDefinition.get_total_dr()/get_total_dt() и валидация починены (скрипт не компилировался: Dictionary возвращался как int). 	ests/test_inventory_equipment.gd 30/30.
- 2026-12-14: Менеджер слотов сохранений SaveLoadUI (10 слотов, метаданные, загрузка/сохранение/удаление с подтверждением, EventBus-запросы), кнопки в главном меню и паузе. 	ests/test_save_load_ui.gd 30/30.
- 2026-12-14: Bloody Mess: `combat_system.gd::last_death_gory` + `_player_has_bloody_mess()` помечают смерть как кровавую для UI (визуально, без числового бонуса — actions.cc:208-235); player combat 58/58, полная регрессия 14 файлов зелёная.
- 2026-12-14: Единый прогон тестов `scripts/tools/run_all_tests.ps1` (tests/ + scripts/tests/): выявил давний дефект — `CombatSystem` вне дерева сцены падал на `get_node_or_null("/root/...")`. Исправлено helper'ом `_autoload(name)` (12 мест): возвращает null вне дерева. `test_critical_fidelity` 29/29; C-6 (19-step playthrough) подтверждён DONE — 19/19 без SKIP; полный прогон 29 файлов, FAILED: 0.
- 2026-12-14: Android-рендерер: `renderer/rendering_method.mobile="gl_compatibility"` (base-настройка на Android не применялась, mobile-тег перекрывал её и по умолчанию тянул Vulkan). Release APK `builds/android/RADZONE_Release_2026-12-14_signed.apk` 188,054,913 B, SHA256 `DB8605C02F828E800A91F386F168B4BE0F10055A616B55A9453AB4EE56A5E33C`, подписан release-ключом через `scripts/tools/export_android_release.ps1`.
- 2026-12-14: Интерактивная проверка на эмуляторе: окно приложения — ландшафт 1920x1080 (xf scale 1.5), отображается повёрнутым в портретном фреймбуфере; главное меню рендерится, тап центра НОВАЯ ИГРА (портретные координаты (465,959)) открывает следующую сцену. Экран создания персонажа не рисуется на SwiftShader: `Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)` для CanvasShaderGLES3. Прежнее утверждение об отображении CharacterCreationUI на Android интерактивно НЕ подтверждено. Debug APK для локального теста требует resources.arsc stored + zipalign (`scripts/tools/fix_apk_arsc.py`), иначе INSTALL_PARSE_FAILED.
- 2026-12-14: Автосейв при переходе между локациями + починка death screen: сигналы кнопок (`load_requested`/`menu_requested`) никто не подключал, добавлены connect'ы и кнопка «Load Autosave» (`save_system.gd`: `autosave()/has_autosave()/load_autosave()/delete_autosave()`, отдельный `autosave.save`); `delete_save()`/`delete_autosave()` теперь удаляют через открытый каталог (DirAccess.remove_absolute не разрешает user://). test_player_death 32/32, полный прогон 29 файлов FAILED: 0.
- 2026-12-14: Диагноз «чёрного экрана» на Android-эмуляторе: не дефект игры, а `CanvasShaderGLES3` link failure при `GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)` на SwiftShader; CharacterCreationUI открывается по ENTER (дерево узлов в logcat), рендер на эмуляторе невозможен, на реальных устройствах лимит обычно 1024+.
- 2026-12-14: Данные мировой карты из оригинальных CITY.TXT + WORLDMAP.TXT: `scripts/tools/gen_worldmap_data.py` → `licensed_data/generated/worldmap_data.json` (gitignored; 49 areas, 20 плиток 4x5 по 7x6 ячеек, 76 encounter-таблиц, 110 групп). Размер карты 1400x1500 выведен из данных (макс. координата города 1433, num_horizontal_tiles=4, «7 X 6»). Рантайм `scripts/campaign/worldmap_data.gd` (`WorldmapData`, fail-soft): пиксель→плитка→ячейка, частоты встреч ([Data]), взвешенные роллы встреч с условиями If(Player(Level))/If(Global(n)), pid-роллы групп. `tests/test_worldmap_data.gd` 42/42.
- 2026-12-14: Оверлей карты показывает реальные позиции городов: `WorldmapData.world_size()` (сетка плиток), `map_overlay.gd` масштабирует координаты в схематичную карту-точки (`MapCanvas`, ColorRect-маркеры, текущая локация подсвечена) и дописывает `(x, y)` к строкам списка; чистая раскладка вынесена в `static build_marker_layout()`. `tests/test_map_overlay_positions.gd` 14/14, `test_worldmap_data` 44/44.
- 2026-12-14: Переход с оверлея карты: `CampaignRoot.travel_to(to_id) -> bool` (публичный, `_on_exit_interacted` делегирует в него), кнопка «Перейти» у каждой локации с доступностью по `static travel_state()`, которая опирается на те же правила графа `WorldMap.can_travel`. `tests/test_map_overlay_positions.gd` 21/21, `test_pause_options` 71/71.
- 2026-12-14: Случайные встречи при переходе: `WorldmapEncounters` (ролл на середине отрезка, фаза дня от игровых часов с отсчётом от 8:00, выбор криттеров группы, комбатанты по прототипам через `CritterProtoLoader.build_combat_overrides`), `CampaignRoot._roll_travel_encounter()` запускает бой через `GameManager.start_combat()`; видимые NPC встречи вокруг игрока (`_spawn_encounter_npcs`) убираются по `combat_ended`, XP — из `experience` прототипа (`xp_value`); `area_position()` сопоставляет имена без учёта регистра. `tests/test_worldmap_encounters.gd` 45/45.
