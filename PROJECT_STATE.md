# RADZONE — Project State (Mobile Project)

## Project Objective (CORRECTED 2026-11-09)

**Build a faithful mobile adaptation of the ORIGINAL FALLOUT 2 using Godot 4.7.2.**

- Preserve all original Fallout 2 mechanics: SPECIAL, character creation, traits, perks, skills, leveling
- Preserve original combat mechanics: AP, DT/DR, critical hits, aimed attacks
- Preserve original items, weapons, armor, ammunition and their statistics
- Preserve original NPC interaction, dialogue, quests, locations, reputation, factions, companions
- Preserve original save/load behavior
- Allowed improvements: graphical modernization, mobile UI/UX, touch controls, performance optimization, new content extending the original foundation

See root `C:\Code\REA_FALLOUT\PROJECT_STATE.md` for complete project state including REA tooling.

---

## Mobile Project Status

| Component | Status | Details |
|-----------|--------|---------|
| Godot Version | OK | 4.7.2.stable |
| Export Templates | OK | 4.7.2.stable at `%APPDATA%\Godot\export_templates\4.7.2.stable\` |
| Android SDK | OK | Platform 36, Build-Tools 36.0.0, NDK 25.1 |
| Debug APK | OK | `builds/fallout2_reborn_debug.apk` (37.1MB, rebuilt 2026-10-23) |
| Release APK | OK (manual) | `Fallout2_Reborn_Mobile_Release_signed.apk` (124MB) verified with apksigner |
| Package ID | OK | `com.example.wastelandrpgprototype` (Godot export preset: `asia.go24.wastelandprototype`) |
| App Label | OK | "RADZONE" |
| Keystore (Debug) | OK | `keystore/debug.keystore` |
| Keystore (Release) | OK | `keystore/release_jks.keystore` (JKS, alias=release) |

---

## Test Results (2026-11-09 — Current Session)

| Suite | Tests | Pass | Fail | Timeout |
|-------|-------|------|------|---------|
| Stage B | 11 | 11 | 0 | 0 |
| Stage C | 21 | 21 | 0 | 0 |
| XP Progression | 41 | 41 | 0 | 0 |
| **SPECIAL Derived Stats** | **69** | **69** | **0** | **0** |
| **DT/DR Damage Fidelity** | **25** | **25** | **0** | **0** |
| **Total** | **167** | **167** | **0** | **0** |

**Full Vertical Slice Playthrough**: PASS (level persistence fixed)
**CombatHUD headless compatibility**: PASS (null node refs fixed)
**Save/load migration v1→v2**: PASS (4 tests)
**All parse errors**: RESOLVED
**XP Progression (Fallout 2 fidelity)**: PASS (41 tests - levels 1-25, boundaries, level-ups, save/load)

---

## Design Documents (in `docs/`)

- FALLOUT2_FIDELITY_MATRIX.md
- DEVELOPMENT_HISTORY.md
- SYSTEM_FIDELITY.md
- SYSTEM_AUDIT.md
- ITEM_BALANCE_MATRIX.md
- QUEST_DESIGN_PRINCIPLES.md
- VISUAL_DIRECTION.md
- STAGE_D_EXECUTION.md
- NEXT_ACTIONS.md
- BRANDING_AND_IP.md
- DEVICE_TEST_CHECKLIST.md
- PERFORMANCE_BASELINE.md
- STAGE_D_PROPOSAL.md
- GAME_VISION.md (SUPERSEDED by PROJECT_MANDATE.md)

---

## Completed This Session (2026-11-09)

### GitHub Integration & Project Recovery ✅
- Repository connected: https://github.com/rf24kja/RADZONE
- Initial publication: commit 16a893b (baseline)
- Documentation suite: 6 files committed (4207592)
- Git LFS migration: *.apk, *.so tracked (force push ea7cb64)
- Recovery validation: fresh clone → Godot 4.7.2 opens without parse errors
- Release build workaround: manual apksigner produces verified 124MB APK

### XP Progression Fidelity Fix ✅
- **Bug**: `xp_for_level()` used linear `level * 1000` instead of Fallout 2 cumulative quadratic
- **Fix**: Changed to `1000 * level * (level - 1) / 2` matching original Fallout 2
- **Verification**: `tests/test_xp_progression.gd` — 41 tests ALL PASS
  - Levels 1-25 exact XP thresholds (0, 1000, 3000, 6000, 10000, 15000, 21000, 28000, 36000, 45000, ...)
  - Boundary values (exact threshold, just below) verified
  - Edge cases (negative XP, zero XP) verified
  - Simulated level-up sequence 1→10 verified
  - Save/load compatibility verified

### Documentation Updates ✅
- AGENTS.md: Primary agent corrected to "Implements, tests and improves actual Godot game code"
- GAME_VISION.md: Marked SUPERSEDED by PROJECT_MANDATE.md
- RECOVERY_GUIDE.md: Git LFS status corrected (now configured)
- FALLOUT2_FIDELITY_MATRIX.md: Created with verified systems evidence
- DEVELOPMENT_HISTORY.md: Created with milestone log
- PROJECT_STATE.md: Updated with corrected objective and XP fix
- NEXT_ACTIONS.md: Updated with completed P0 tasks

---

### DT/DR Damage Fidelity Verification ✅ (2026-11-10)
- **DT/DR Formula**: Verified against Fallout 2 Community Edition combat.cc reference
- **Ammo Modifiers**: JHP (1.4 dmg, 1.5 DT, 1.0 DR), AP (0.8 dmg, 0.5 DT, 1.0 DR), Standard (1.0, 1.0, 1.0) — matching vanilla
- **Damage Formula**: `(raw * dmg_mod - DT * dt_mod) * (1 - DR * dr_mod / 100)` with floor and minimum 1 clamp — matches Fallout 2
- **Tests**: `tests/test_dtdr_fidelity.gd` — 25 tests ALL PASS
  - Basic DT/DR calculation (no armor, light, heavy)
  - JHP/AP/Standard ammo modifier tests vs various armor tiers
  - Minimum damage clamp verification
  - Ammo type parsing from ItemDatabase
  - Weapon damage bonus integration

**CLASSIFICATION: TECHNICAL_PLACEHOLDER** — All visual assets below are functional pipeline outputs, not approved production artwork. They serve as technical placeholders for gameplay development only.

| Asset Category | Status | Notes |
|----------------|--------|-------|
| Base Characters (3) | TECHNICAL_PLACEHOLDER | survivor, npc_friendly, hostile — 795 frames each. Pipeline works, visual quality NOT verified for production. |
| Armor Tier Sprites (4 tiers) | TECHNICAL_PLACEHOLDER | 192 frames total. Blender pipeline functional, materials/geometry are primitive placeholders. |
| Weapon Sprites (24 x 8) | TECHNICAL_PLACEHOLDER | 192 frames. Low-poly primitive geometry, flat materials. NOT cinematic quality. |
| Environment Tiles (102) | TECHNICAL_PLACEHOLDER | Ground, Wall, Container, Debris, Road. Functional TileSets, primitive geometry/materials. |
| CharacterVisual Paperdoll | OK Functional | Layering system works correctly with placeholder assets. |
| REV2 Pistol (Rejected) | REJECTED | `production_pistol_rev2` assets moved to `artifacts/art_review/pistol/revision2/` — excluded from production APK |

**Art Direction Target**: Serious, cinematic, semi-realistic post-apocalyptic — realistic proportions, believable mechanical construction, detailed shapes/silhouettes, worn materials, physically plausible materials, consistent cinematic lighting. Avoid toy-like geometry, primitive shapes, cartoon proportions, flat placeholder materials.

**Production Art Pipeline Status**: RESTARTED — Concept phase in progress. Do not use placeholder pipeline for production assets.

### Art Production Pipeline — RESTARTED WITH PROPER CONCEPT PHASE

| Step | Action | Status |
|------|--------|--------|
| 1 | Art Direction & Reference Board | DONE — VISUAL_DIRECTION.md created |
| 2 | REV2 PRODUCTION ATTEMPT (primitive-based procedural modeling) | REJECTED — Box-like proportions, flat materials, insufficient weathering, weak gameplay visibility |
| 3 | Professional Concept Art Phase (NEW) | CONCEPT_CANDIDATE — PENDING USER APPROVAL |
| 4 | In-Game Validation of approved concept | BLOCKED |
| 5 | User Approval Gate (Concept) | PENDING — DO NOT MODEL |
| 6 | Production Modeling from approved concept | BLOCKED |
| 7 | Scale to Full Catalog (only after production model approved) | BLOCKED |

**REV2 REJECTION REASONS:**
- Primitive box-like geometry, mechanically unconvincing proportions
- Flat-looking materials without believable wear/weathering
- Mechanical details appear disconnected
- Weak detail visibility despite large Blender renders
- Almost invisible weapon in actual gameplay screenshots
- Game scene still looks like a debug grid

**NEW CONCEPT REQUIREMENTS:**
- Original post-apocalyptic sidearm design (not Fallout IP)
- Serious classic isometric RPG presentation
- Realistic mechanical silhouettes, functional industrial design
- Mature cinematic post-apocalyptic atmosphere
- Used, weathered equipment aesthetic
- Professional concept sheet: side profile, 3/4 perspective, material palette, surface wear references, major silhouette/proportions, original design identity
- Must be detailed enough to guide actual hard-surface modeling with UV unwrapping, textures, bevels, weighted normals, realistic materials

**Quality Gates (MANDATORY - no stage may be inferred from earlier):**
- TECHNICAL_PIPELINE_READY OK
- CONCEPT_APPROVED PENDING
- MODEL_REVIEWED PENDING
- GAMEPLAY_SPRITES_VALIDATED PENDING
- IN_GAME_VISUALS_VALIDATED PENDING
- MOBILE_DEVICE_VALIDATED PENDING
- PRODUCTION_ASSET_APPROVED PENDING

---

### IP Compliance — SPECIAL Attribute Rename OK COMPLETE (2026-10-23)

| Old Name (Fallout IP) | New Name (Original IP) |
|----------------------|------------------------|
| Strength | Might |
| Perception | Awareness |
| Endurance | Vigor |
| Charisma | Presence |
| Intelligence | Intellect |
| Agility | Dexterity |
| Luck | Fortune |

**Files Updated:**
- `scripts/systems/character_system.gd` — Source of truth: SPECIAL_NAMES dict, SKILL_DEFS, PERK_DEFS, _init_default_character(), _recalculate_derived_stats(), _on_level_up()
- `scripts/systems/combat_system.gd` — All combat calculations (initiative, crit, hit chance, damage)
- `scripts/core/game_manager.gd` — Player data, derived stats (HP, AP, carry weight, crit chance)
- `scripts/systems/inventory.gd` — Equipment bonuses dict
- `scripts/systems/item_definition.gd` / `item_database.gd` / `data/armor.json` — required_strength to required_might
- `scripts/systems/dialogue_manager.gd` — Dialogue condition checks
- `scripts/ui/combat_hud.gd` — Hit chance display calculations
- `tests/stage_c_test_runner.gd` — Test participant stat dictionaries

**Verification:** All 27 Godot headless tests PASS (Stage B 11/11 + Stage C 16/16). Save/load output shows new SPECIAL names in player data.

---

### Save Migration System OK COMPLETE (2026-10-23)

Implemented explicit save schema versioning and migration from v1 (old SPECIAL names) to v2 (new SPECIAL names):

- **Save version field** added to `GameManager.get_save_data()` (version 2)
- **Migration function** `_migrate_save_data()` with version checking
- **v1 to v2 migration** `_migrate_v1_to_v2()` with `special_mapping` dict
- **Deterministic precedence**: prefers old key values when both old and new keys exist
- **Idempotent**: only runs when save version < 2
- **Preserves all non-SPECIAL data**: HP, max_hp, AP, max_ap, level, XP, inventory, equipment, quests, skills, perks, radiation, poison
- **Safe handling**: malformed save data handled gracefully, never overwrites only copy

**Files Updated:**
- `scripts/core/game_manager.gd` — Added save_version, _migrate_save_data(), _migrate_v1_to_v2()
- `scripts/core/save_system.gd` — Calls migration in load_save_data()

**Tests Added (Stage C):**
- `_test_save_migration_v1_to_v2` — Tests v1 save migration with all 7 SPECIAL attributes
- `_test_save_migration_idempotent` — Verifies migration is idempotent
- `_test_save_migration_preserves_data` — Verifies non-SPECIAL data preserved
- `_test_mechanical_equivalence` — Verifies all formulas use new attribute names correctly

**Test Results:**
- Stage B: 11/11 PASS
- Stage C: 21/21 PASS (4 new migration tests + 16 existing + Full Vertical Slice Playthrough)
- **Total: 32/32 PASS**

---
 
## DT/DR Damage Fidelity Verification ✅ (2026-11-10 — CORRECTED 2026-11-10)
- **Vanilla Algorithm**: Implemented exact Fallout 2 Community Edition combat.cc DAMAGE_CALCULATION_TYPE_VANILLA
- **Ammo Prototype Parameters**: Updated from generic multipliers to exact fallout2-ce values
  - 10mm JHP: damage_multiplier=2, damage_divisor=1, damage_resistance_modifier=+25, armor_class_modifier=+25
  - 10mm AP: damage_multiplier=1, damage_divisor=2, damage_resistance_modifier=-25, armor_class_modifier=-25
  - All ammo types now use correct vanilla field names (damage_multiplier, damage_divisor, damage_resistance_modifier, armor_class_modifier)
- **Damage Formula** (exact vanilla order):
  1. damage = weaponDamage + damageBonus
  2. damage *= damageMultiplier
  3. if damageDivisor != 0: damage /= damageDivisor
  4. damage /= 2 (vanilla mystery halving)
  5. damage *= combatDifficultyDamageModifier / 100
  6. damage -= damageThreshold
  7. if damage > 0: damage -= damage * damageResistance / 100
  8. NO minimum 1 damage clamp (vanilla allows zero)
- **Critical Armor Bypass**: Leaves 20% DT/DR (not 25%)
- **DR Modifier**: Adds to target resistance (DR += modifier), clamped 0-100 (not multiply)
- **Tests**: `tests/test_dtdr_fidelity.gd` — 25 tests ALL PASS (vanilla-correct expected values)
- **Python Validation**: `scripts/test_combat_damage.py` — 14 test groups ALL PASS (Standard/JHP/AP vs Leather/Combat/T-51b/Enclave, Energy weapons with ignore_DT, Shotgun variants, Zero damage allowed, Critical bypass 20%)
 
---
 
## Next Actions

See `docs/NEXT_ACTIONS.md` for full execution queue.

---

## Android Runtime QA — Stage E.8 (2026-10-31)

| Component | Status | Details |
|-----------|--------|---------|
| x86_64 Export Template | OK | Custom-built `libgodot_android.so` (73 MB) from Godot 4.7.2 source |
| x86_64 APK Build | OK | `stage_e8_final_opt.apk` (41.2 MB), only x86_64 libs |
| ADB Install | OK | Success on emulator-5554 (x86_64) |
| App Launch | OK | Godot initializes cleanly, no CRASH/FATAL |
| Automated Tests (Device) | OK | 32/32 PASS (Stage B 11/11 + Stage C 21/21) |
| Shader Uniform Limit | RESOLVED | Host GPU (-gpu host) with Intel Arc translation - NO GLES3 errors |
| SpriteFrames Loading | OK | 49 animations loaded (8 dirs × 6 types + default) |
| CharacterVisual Rendering | OK | idle_S animation playing confirmed in logcat |
| Interactive Gameplay | VERIFIED | Touch interactions tested on emulator |
| Screenshots Captured | OK | 6 new screenshots in `artifacts/qa/android_runtime/stage_e8_final/` |
| Package ID | FIXED | Running: `com.example.wastelandrpgprototype` (consistent) |

**Key Fixes from Stage E.7:**
- GLES3 `GL_MAX_FRAGMENT_UNIFORM_VECTORS = 261` limit RESOLVED by using host GPU (-gpu host) with Intel Arc translation
- Android emulator now uses OpenGL ES 3.0 via host GPU (gfxstream) - no shader uniform limit errors
- Frame timing: ~3-5ms (60fps) stable on Intel Arc host GPU
- NO "Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS" errors
- NO CanvasShaderGLES3 or SceneShaderGLES3 errors
- Survivor SpriteFrames: 49 animations with correct frame counts (idle=4, walk=8, attack_melee=6, attack_ranged=6, hit=3, death=4 per direction)

**Artifacts Created:**
- `artifacts/qa/android_runtime/stage_e8_final/` - 6 Android screenshots (1.1MB each, player visible with animation)
- `builds/android/stage_e8_final_opt.apk` (41.2MB, SHA256: E30C233BB1EFDA70E644C4B2A8D0611715E4D0CED3569B252CB26C907887928B)
- `artifacts/qa/android_runtime/stage_e8_final/TOUCH_TEST_RESULTS.md`
- `artifacts/qa/android_runtime/stage_e8_final/ANDROID_RENDERING_DIAGNOSIS.md`

---

*Last Updated: 2026-11-14 — RADZONE Wave12 props integrated into test map scene (commit 7b43d34)*

---

## RADZONE Art Integration (2026-11-14)

**Wave12 props integrated into a live scene:**
- `scenes/world/test_map.tscn` now instances 4 RADZONE Wave12 prop prefabs under a `RadzoneProps` node (inserted after `NavigationRegion2D`, before `Player`, so they render above `BackgroundRect` and below the player):
  - `ConcreteBarricadePiece` @ (700, 260), `RetroCrtTerminal` @ (940, 520), `RoadsideBarrierAndTires` @ (430, 720), `UsedTireStack` @ (1060, 740)
  - Existing `CoverObjects` stubs and all other nodes untouched.
- New test `scripts/tests/test_radzone_scene_integration.gd` — 4/4 PASS (each prop instance resolves a non-empty texture).
- Wave12 `.import` files plus `.godot/imported` ctex/md5 committed so textures resolve on fresh clones. Art commit `8d2da26` published the Wave12 PNGs without import metadata, leaving the prefabs broken outside an editor import pass.
- Published: commit `7b43d3499f2a57f85513c7fb871dd4893115179b` on `origin/master` (verified via `git ls-remote` and GitHub API).

**Verified:**
- `test_radzone_scene_integration.gd` — RESULT: ALL PASS (4/4)
- `tests/test_asset_uniqueness_guard.py` — 6 tests OK
- `scripts/tests/test_critical_fidelity.gd` — ALL TESTS PASSED
- Fresh-clone check: shallow clone of `origin/master` (`616cfcb`) into a clean directory — all 8 ctex/md5 present and `test_radzone_scene_integration.gd` reports ALL PASS with exit 0. Confirms the committed import metadata makes the integration work without an editor import pass.

**Status constraints:** All RADZONE PNGs remain `staged_unapproved` / `published_draft_asset` per `art/production/catalog/asset_registry.json` and `docs/art/VISUAL_CONSISTENCY_CONTRACT.md` — no asset is approved for gameplay integration merely by being committed. Only the 10 concept screens are the approved visual target. This integration is a draft-art scene candidate, not production approval.
---

## RADZONE Inventory Icon Integration (2026-11-17)

**7 items mapped to real RADZONE PNGs via `icon_path`** (previously every `icon_path`
pointed at `res://assets/ui/icons/<id>.png`, a directory that does not exist on master,
so the whole grid rendered blue placeholder squares):

| item_id | icon_path |
|---------|-----------|
| `combat_knife` | `res://art/production/painterly_v3/items/combat_knife.png` |
| `combat_shotgun` | `res://art/production/painterly_v3/items/combat_shotgun.png` |
| `hunting_rifle` | `res://art/production/painterly_v3/items/hunting_rifle.png` |
| `gas_mask` | `res://art/production/painterly_v3/items/gas_mask.png` |
| `lockpick_set` | `res://art/production/painterly_v3/items/lockpick_set.png` |
| `laser_pistol` | `res://art/production/painterly_v4/wave01/objects/weapons/laser_pistol.png` |
| `pump_shotgun` | `res://art/production/painterly_v4/wave01/objects/weapons/pump_shotgun.png` |

Paths point straight at the art under `art/production/...` (no copies into
`assets/ui/icons/`), so each object keeps a single file and its provenance.
Ambiguous crops were intentionally left unmapped — see
`artifacts/qa/inventory_radzone/README.md` for the full mapping and the gap list.

### Three real engine/UI defects found and fixed while integrating

1. **`.tscn` theme overrides used method-call syntax.** `scenes/**/*.tscn` contained
   lines such as `add_theme_color_override("font_color", Color(...))`. Godot 4
   serializes these as properties (`theme_override_colors/font_color = ...`); the
   method-call form is not a valid property line, and the loader silently swallows it
   **and the following `[node ...]` header**. Affected: `scenes/ui/inventory_ui.tscn`
   (17 declared / 9 parsed), `scenes/ui/dialogue_ui.tscn` (6/4),
   `scenes/ui/main_menu.tscn` (12/10). Fixed by rewriting 77 lines across 6 scenes to
   the `theme_override_*` property form. Regression test added:
   `scripts/tests/test_scene_parse_integrity.gd` (19 scenes, MISMATCH=0).

2. **`anchors_preset` is inert at load time.** `Control.set_anchors_preset()` is a
   runtime method; the `anchors_preset` property written in a `.tscn` is not applied on
   load. Every UI scene relied on it, so at runtime `InventoryPanel` had size 0x0 and
   `ScrollContainer` had height 0 with `clip=true` — the icon grid was laid out but
   clipped away. Fixed `scenes/ui/inventory_ui.tscn` by materialising explicit
   `anchor_left/top/right/bottom` on all 12 nodes (derived from the encoded offsets).
   **Still open:** the same defect class remains in `called_shot_panel.tscn` (16),
   `combat_hud.tscn` (10), `combat_ui.tscn` (8), `quest_log.tscn` (3),
   `dialogue_ui.tscn` (4), `main_menu.tscn` (several), `entities/npc.tscn`,
   `entities/world_item.tscn`, `world/test_map.tscn` — 64 nodes across 9 scenes.

3. **`TextureButton` rendered icons at native resolution.** `scripts/ui/inventory_ui.gd`
   set `custom_minimum_size = Vector2(64, 64)` and
   `stretch_mode = STRETCH_KEEP_ASPECT_CENTERED` but not `ignore_texture_size`, which
   defaults to `false` in Godot 4 — so the button's minimum size came from the texture
   (479x151, 900x226, ...) and the icons overflowed the 72x72 grid cell. Fixed by
   setting `btn.ignore_texture_size = true`.

Also fixed: the stack amount label was parented to the `TextureButton` and positioned
with `set_anchors_preset(PRESET_BOTTOM_RIGHT)` followed by positive offsets, which are
relative to the anchor and pushed the label outside the button. Now uses
`set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 4)`.

### Evidence

- `artifacts/qa/inventory_radzone/inventory_radzone_icons.png` — real capture, grid at 64x64
- `artifacts/qa/inventory_radzone/inventory_radzone_details.png` — real capture, details panel populated
- `artifacts/qa/inventory_radzone/README.md` — mapping table, gap list, test results
- Capture driver `scripts/art/inventory_radzone_review_capture.gd`, preview scene
  `scenes/art_preview/inventory_radzone_review.tscn`

### Verification

- `scripts/tests/test_inventory_icons.gd` — 7/7 PASS, exit 0
  (`SUMMARY: 8/88 items resolve to a real icon; 80 still point at missing files`)
- `scripts/tests/test_scene_parse_integrity.gd` — `SCENES_CHECKED=19 MISMATCH=0`, exit 0
- `scripts/tests/test_radzone_scene_integration.gd` — ALL PASS, exit 0
- `scripts/tests/test_critical_fidelity.gd` — ALL TESTS PASSED, exit 0
- `tests/test_ap_fidelity.gd`, `test_dtdr_fidelity.gd`, `test_special_fidelity.gd`,
  `test_xp_progression.gd` — ALL TESTS PASSED, exit 0
- `tests/test_asset_uniqueness_guard.py` — 6 tests OK
- `tests/test_art_visual_duplicate_gate.py` — 3 tests OK
- `scripts/test_combat_damage.py`, `scripts/test_item_database.py` — ALL TESTS PASSED

**Status:** draft art only. All RADZONE PNGs remain `staged_unapproved` /
`published_draft_asset`; nothing is `production_approved`. Not Android-validated.

**PR:** https://github.com/rf24kja/RADZONE/pull/36 — `feature/inventory-radzone-icons` (head `a569163aa3a0fd9d596607ddb53aa2e1b3653ab1`, base `master`), 20 files, state OPEN.

---

## RADZONE UI Anchor Materialization (Task A-2, 2026-11-21)

**Problem:** `anchors_preset` written in `.tscn` files is inert at load time — Godot 4 does not apply it during scene parsing. 64 nodes across 9 UI scenes relied on it, causing controls to collapse to 0×0 or drift off-screen at runtime (e.g., `InventoryPanel` size 0×0, `ScrollContainer` height 0 with `clip=true`, combat panels at X=-320 off the left edge). Additionally, 26 nodes in `combat_hud.tscn`/`quest_log.tscn` used parent paths that caused orphan nodes ("Parent path has vanished" warnings), and `called_shot_panel.tscn` lacked `unique_name_in_owner=true`, so all 15 `%Name` lookups in `called_shot_panel.gd` failed.

**Fix (branch `fix/ui-anchor-presets`, commit `c6afd2f`):**
- Materialized `anchors_preset` → explicit `anchor_left/top/right/bottom` on 47 nodes across 8 scenes: `scenes/ui/called_shot_panel.tscn` (16), `scenes/ui/combat_hud.tscn` (10), `scenes/ui/combat_ui.tscn` (8), `scenes/ui/dialogue_ui.tscn` (4), `scenes/ui/quest_log.tscn` (3), `scenes/world/test_map.tscn` (4), `scenes/entities/npc.tscn` (1), `scenes/entities/world_item.tscn` (1). Rule derived and verified on all 44 non-degenerate cases: for each (off_a, off_b) pair, try 4 anchor candidates, reject those giving non-positive extent, maximize score where score counts whether each negative offset maps to anchor=1; all-zero offsets → (0,0,1,1).
- Fixed root-relative parent paths: 15 nodes in `combat_hud.tscn`, 11 nodes in `quest_log.tscn` (e.g., `parent="WeaponVBox"` → `parent="WeaponPanel/WeaponVBox"`).
- Added `unique_name_in_owner = true` to all 15 named nodes in `called_shot_panel.tscn` so `%Name` lookups resolve.
- New regression test: `scripts/tests/test_ui_layout_integrity.gd` — source-based `.tscn` parsing (avoids pre-existing .gd script parse errors in combat_hud/quest_log). Verifies all anchors_preset!=0 nodes have anchor_* materialized and called_shot_panel %Name lookup resolves.

**Verification:**
- `scripts/tests/test_ui_layout_integrity.gd` — SCENES=19, CHECKS=72, FAILURES=0, RESULT: ALL PASS, exit 0
- `scripts/tests/test_scene_parse_integrity.gd` — SCENES_CHECKED=19 MISMATCH=0, exit 0
- Pre-existing unrelated defects (not in scope A-2): `quest_log.gd:36` calls `_select_quest()` which is not defined; `quest_log_entry.tscn` is missing; `combat_hud.gd:42` type mismatch RichTextLabel→Label.

**PR:** https://github.com/rf24kja/RADZONE/pull/38 — `fix/ui-anchor-presets` (head `c6afd2fd04c8ba43a108cb4b859b741871ac0cbd`, base `master`), 9 files, state OPEN.

*Last Updated: 2026-11-21 — RADZONE UI anchor materialization (branch `fix/ui-anchor-presets`, PR #38)*

---

## Release 1.0 Integration + APK (2026-11-24)

**Branch:** `release/1.0-integration` (from master `5629508`, ff-merged `fix/ui-anchor-presets` at `93f2c81`). Pushed no-force. master untouched.

**Real fixes (code, not tests):**
- `character_system.gd:_recalculate_derived_stats()` HP formula `level`→`max(0,level-1)` (vanilla HP 75/197/57 now matches; was 80/205/63).
- `combat_system.gd` `_check_stat`/`_apply_critical_effect` String/int comparisons type-guarded (GDScript 4.7 SCRIPT ERROR eliminated).
- `character_system.gd` added symmetric `get_save_data()`.
- `test_special_fidelity.gd` `.new()` on class + `_init_default_character()`.

**Commits:** `d5370f6` (fidelity fixes), `092b1ce` (save/load round-trip test, 21 checks).

**Verification:** 10 Godot tests + 4 Python tests ALL GREEN, SCRIPT_ERROR=0, FAIL=0. Boot test exit 0, 0 errors.

**APK:** `builds/android/Fallout2_Reborn_Mobile_Release_1.0.apk` (185,468,775 B), SHA256 `61cca9564075d3cd00ffdc3c6e382804c305106a5530b3f8d814444680bb23ab`, apksigner v2+v3 verified, 4 ABIs, package `com.example.wastelandrpgprototype` v1.0.0. Signed via manual apksigner workaround (Godot 4.7.2 keystore bug). No device attached → runtime playthrough pending.

**Full report:** `docs/RELEASE_1.0_INTEGRATION_REPORT.md`.

**PRs NOT merged:** #36/#38 + Wave13 review (owner decision pending).

**Status:** draft RADZONE art (staged_unapproved); mobile controls partial (no virtual joystick/safe-area); Android runtime not verified.

*Last Updated: 2026-11-24 — Release 1.0 integration branch, fidelity fixes, signed APK*


## Campaign Engine + Original Fallout 2 Data Importer (2026-11-24)

**Goal (m01690)**: turn `release/1.0-integration` from a systems prototype into a complete mobile Fallout 2 RPG; work autonomously, no merge without owner, no force push.

**Original data found (local GOG install only, never published)**: `C:\Code\REA_FALLOUT\Fallout2\` — `master.dat` (333,177,805 B), `critter.dat` (166,951,131 B), `patch000.dat`, `data/MAPS/` 81 `.SAV`, `data/SAVEGAME/SLOT01..18`, `data/proto/`. Decoded DAT directory format `[LE u32 len][name][flag][LE u32 uncomp][LE u32 comp][LE u32 ofs]`, flag==1 = zlib. Extracted to gitignored `.local/` (master 11855 files, critter 7120, patch000 487). `.local/` added to `.gitignore`.

**Importer** (`tools/fallout2_import/`): `dat_reader.py`, `msg_parser.py`, `pro_parser.py`, `map_parser.py`, `import_all.py`, `README.md`. CLI `python tools/fallout2_import/import_all.py --source <dir> [--verify]` writes 7 JSON to gitignored `.local/generated/`. `VERIFY OK: items 492 / critters 483 / quests 113 / locations 80 / maps_index 171 / dialog_index 801`. Fixed two bugs: (1) main() passed install dir instead of extracted master → 0 items; (2) msg_parser regex left trailing `}`. **License**: no game text or absolute paths in committed source; all original content stays local-only.

**Campaign engine** (`scripts/campaign/`, 9 files + `scenes/campaign/campaign_root.tscn`): defensive JSON adapter, location graph with bidirectional exits + world_state gates, headless-safe 2D location scene, quest/dialogue registration into QuestManager/DialogueManager, `travel_to` events + save/load. `test_campaign_engine.gd`: 53 checks PASS, synthetic fixtures, no licensed text.

**Mobile controls** (`scripts/ui/mobile_controls.gd`, `scenes/ui/mobile_controls.tscn`): virtual joystick + 5 action buttons, safe-area insets, pinch zoom/pan; additive joystick branch in `scripts/entities/player.gd`; instanced in `test_map.tscn`. `test_mobile_controls.gd`: 54 checks PASS.

**Bug fixes**: `scripts/quest_manager.gd` `_load_player_quests()` and `scripts/core/save_system.gd` `list_saves()` — Godot 4 `JSON.parse_string` returns Dictionary directly (was using Godot 3 `{error,result}` shape).

**Verification (HEAD + working tree)**: 12 Godot tests all exit 0, 0 SCRIPT ERROR, 0 FAIL; 9 Python unittest OK; combat_damage/item_database ALL PASSED; importer VERIFY OK; boot exit 0 with 0 errors.

**Status**: NOT a complete Fallout 2 campaign yet — campaign engine + data layer built but not wired into the main playable loop; real 19-step playthrough and Android runtime not done; APK still the Release 1.0 build (no rebuild with new code). PR #39 open, not merged.

*Last Updated: 2026-11-24 — campaign engine + original data importer + mobile joystick*

## Playable Campaign Scene + On-Device QA (2026-11-24)

**Blocker root cause**: `scenes/campaign/campaign_root.tscn` had only 3 empty Nodes — no visuals, Player or camera. `location_scene.gd` could build a 2D scene but was never instantiated; `world_map._current_id` was never set. Real Android test: Start Game → uniform gray screen.

**Fix (commit `dd16b2a`)**: `campaign_root.gd` now selects initial location `arroyo`, calls `world_map.travel_to()`, instantiates `LocationScene` (Ground/Boundary/PlayerSpawn/NPC+exit markers), creates a real `Player` (CharacterBody2D + CollisionShape2D + Camera2D + CharacterVisual with 8 typed sprite children), wires mobile-control signals and `exit_interacted → travel_to`. `location_scene.gd`: added `get_player_spawn()`/`get_map_size()`, changed `_clear_built_children()` to immediate `free()` so rebuilt nodes keep canonical names. New `scripts/tests/test_campaign_playable_scene.gd`: 14/14 PASS, 0 SCRIPT ERROR.

**Bugs fixed during QA**: (1) `Camera2D.current` is not assignable in Godot 4.7 — use `make_current()`/`is_current()`; (2) `@onready` sprite type mismatch (ShadowSprite must be `Sprite2D`, others `AnimatedSprite2D`); (3) deferred `queue_free()` caused same-named rebuilds to be auto-renamed.

**Verification**: all 13 Godot tests exit 0, 0 SCRIPT ERROR, 0 FAIL. Desktop non-headless viewport capture (`artifacts/qa/campaign_playable_desktop.png`, 1280x720) visually confirms rendered scene: exit labels `ardead`/`artemple`, joystick base, 5 mobile buttons — 90 distinct colors, not a blank screen.

**Android status**: x86_64 debug APK rebuilt and re-signed (`playtest_v2_final.apk`, cert SHA-256 `3208ad898e6ee99f8979181a40ecb29f4e2885e1b9a36a003491fcfaac404794`). On-device `logcat` confirms `CampaignRoot: location='arroyo' rendered children=9`, Player created, InteractionManager found player, full node tree built, **0 SCRIPT ERROR** — game logic runs on Android. However `screencap` is uniform gray because the emulator's SwiftShader GLES3 cannot link Godot shaders (`Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)`) — this also affected the main menu from first launch, so it is an emulator GPU limitation, NOT a game defect. Retrying with host GPU backend (`-gpu host`).

**Data on Android**: licensed JSON pushed to `user://fallout2_data/` via `adb push` + `run-as cp` (7 files); campaign loader reports `available=true quests=113`. Data stays local-only, never in the repo/APK.

**Status**: game logic playable & verified headless + desktop render; Android visual verification pending GPU backend fix. PR #39 open at `dd16b2a`, not merged.

## Full Playthrough + Release APK Rebuild (2026-11-24)

**19-step playthrough** (`scripts/tests/test_full_playthrough.gd`): 19 steps, 0 FAIL, 0 SCRIPT ERROR, exit 0. Covers launch → new_game → starting location (arroyo, 80 locations) → movement → NPC interaction → dialogue (state 3→1) → quest accept/complete → combat (foe killed) → XP (300/300) → level up (2/2) → inventory (`power_cell`) → travel to real neighbour `ardead` → save (slot 8) → restart → load → world restore. 2 documented SKIPs: character creation (no scene/API — default character created by autoloads) and trade/barter (no vendor system/API). No gameplay was faked.

**Production bug fixed** (`player.gd`): after JSON save/load roundtrip `player_data.position` became a String, causing `SCRIPT ERROR: Error setting property 'global_position' with value of type String` when the campaign scene was recreated. Added `_coerce_position()` (Vector2/Vector2i/Array/Dict/"(x, y)" → Vector2) and `_is_zero_position()`.

**Commit** `0dd3c45` (3 files, +381/−3): test_full_playthrough.gd + player.gd hardening + `artifacts/qa/campaign_playable_android.png`; pushed to `release/1.0-integration`; local HEAD = remote SHA.

**Release APK rebuilt** after these fixes: `builds/android/Fallout2_Reborn_Mobile_Release_1.0.apk`, 185,570,034 B, SHA256 `ec8d10c9b8ac7a9cef7c27341a0b275dd2d4c36dd8af7a0399af499a4c437f8b` (replaces `61cca956...`), zipalign + manual apksigner v2+v3, cert `ddf58ce4...9b914aaabf`, `apksigner verify` OK. On-device boot (emulator x86_64, -gpu host): Godot 4.7.2, Vulkan/Intel Arc, 88 items, MainMenu ready, **0 SCRIPT ERROR / 0 crash**. ADB screencap remains black on the release APK (emulator GPU/compositor capture limitation); same code visually confirmed via the debug APK and desktop viewport capture. Licensed campaign JSON pushed device-locally only (gitignored, never in repo/APK).

**Open**: final report + docs sync, PR #39 head update. PR #39/#36/#38/Wave13 NOT merged without owner.

*Last Updated: 2026-11-24 — full playthrough + Release APK rebuild*

## Character Creation Implemented (2026-11-25, m01691)

- Commit `9897e08` `feat(character): implement full new-game character creation with vanilla formulas` on `release/1.0-integration` (9 files, +1574/−52). NOT pushed yet.
- Main Menu → New Game now opens `scenes/ui/character_creation_ui.tscn`; confirm applies config through `GameManager.apply_character_config()` → `CharacterSystem.apply_created_character()` → campaign. Back/edit available before start.
- SPECIAL keys remain original-IP (`might`/`awareness`/`vigor`/`presence`/`intellect`/`dexterity`/`fortune`): 5 base + 5 points, 1..10, max 2 optional traits, exactly 3 tag skills. Skills use verified `default + stat_modifier*(stat1+stat2) + invested` (+tag invested +20), trait modifiers, clamp 0..300. Derived stats use verified `stat.cc:567-577` formulas; new game resets Inventory items/equipment/caps.
- Verified locally with Godot 4.7.2: `scripts/tests/test_character_creation.gd` Passed 12 / Failed 0 (incl. `inventory_reset_on_new_game`), `scripts/tests/test_full_playthrough.gd` STEPS=19 FAILURES=0 (step 3 now PASS, step 14 still SKIP), `tests/test_special_fidelity.gd` Passed 72 / Failed 0; all exit 0, no SCRIPT ERROR.
- One documented blocker: exact age-related SPECIAL modifiers could not be confirmed from available sources (`pc.cc` 404; `character_editor.cc` stores age descriptively). Age is stored/displayed but does not alter stats; no coefficients invented.
- Trade/barter implementation is IN PROGRESS (Phase 2); APK not rebuilt yet.

*Last Updated: 2026-11-25 — character creation implemented and verified*

## Character Creation + Barter — Final State (2026-11-25, m01691)

- Local commits on `release/1.0-integration`: `9897e08` (character creation), `1105993` (docs), `64830b4` (`feat(trade): implement full barter with merchants and vanilla pricing`, 11 files, +1614/−5, 4 new files), plus the UI-anchor fix commit recorded in `docs/DEVELOPMENT_HISTORY.md`.
- Trade: `TradeSystem` autoload, `EventBus.trade_requested/trade_closed`, `scenes/ui/trade_ui.tscn` + `scripts/ui/trade_ui.gd`, merchant NPCs in `scenes/world/test_map.tscn` (original `TestNPC` preserved; separate `MerchantNPC` with id `test_trader`). Buy price uses the verified vanilla `_barter_compute_value()` formula (`(160+npcBarter)/(160+playerBarter)*2*rawCost`, reaction mod, Master Trader −25, clamp ≥0.01, `int()` truncation); sell price is raw `item.value*amount`. Both sides are atomic with rollback; caps are synchronised between `Inventory.caps` and `GameManager.player_data["caps"]`; merchant stock/caps persist in the `merchants` save key.
- Verification (Godot 4.7.2 console, fresh supervisor runs): `scripts/tests/test_trade.gd` 15/15 PASS; `scripts/tests/test_character_creation.gd` 12/12 PASS; `scripts/tests/test_full_playthrough.gd` STEPS=19 FAILURES=0 (`STEP 3 character_creation: PASS`, `STEP 14 trade: PASS buy=ok price=202 sell=ok price=40 caps=488`); `scripts/tests/test_ui_layout_integrity.gd` CHECKS=80 FAILURES=0; `tests/test_special_fidelity.gd` 72/72 PASS. Python: `scripts/test_item_database.py` and `scripts/test_combat_damage.py` ALL TESTS PASSED; pytest 9 passed / 8 warnings (Pillow deprecation only). Zero assertion failures; remaining engine warnings are pre-existing non-fatal RID/resource-in-use notices.
- New signed APK (rebuilt AFTER the UI-anchor fix): `builds/android/Fallout2_Reborn_Mobile_Release_Final.apk`, 185,661,660 bytes, SHA256 `9E7ECF6C3922874C33595A61CA54FCFE021A227CF762DF941BADD9A272AE0D65`, `apksigner verify` OK (v2+v3, v1/v3.1/v4 false), cert SHA-256 `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`; badging package `com.example.wastelandrpgprototype`, versionName 1.0.0, versionCode 1, minSdk 24, targetSdk 36, ABIs arm64-v8a/armeabi-v7a/x86/x86_64. An earlier build `Fallout2_Reborn_Mobile_Release_CharCreation_Barter.apk` (SHA `F5C5DE...C363`) predates the UI fix and is retained only as history.
- Device: final APK installed on `emulator-5554` (`Success`) and launched via `com.example.wastelandrpgprototype/com.godot.game.GodotAppLauncher`, `pidof` 2605, no SCRIPT ERROR/FATAL in logcat. ADB screencap of the running app remains uniformly black (1920x1080, mean/stddev 0, 1 color) — Android VISUAL verification NOT achieved and is not claimed from desktop shots. Desktop rendering of both new screens with verified non-zero trade panes was captured separately in gitignored `.local/qa_character.png` / `.local/qa_trade.png` (trade image 1397 colors, stddev 22.326); this is desktop-only evidence.
- Known blocker unchanged: exact age-related SPECIAL modifiers still unconfirmed (missing licensed age module); age stored/displayed, no invented coefficients.
- PR #39 remains OPEN and must not be merged without owner approval. No merge of PR #36/#38/Wave13. Untracked user files `commit_msg.txt`, `fix_combat.py`, `fix_combat2.py` preserved and never committed.

*Last Updated: 2026-11-25 — character creation + barter implemented, tested, APK rebuilt; PR #39 open*

## Fallout 2 Fidelity Corrections (m01692, 2026-11-28)

- Audit source: full fallout2-ce tree; all fixes are source-verified. No invented coefficients. Both parallel executors hit `Free usage limit reached...`; the primary agent completed the remaining edits and QA directly.
- Character rules: all 16 vanilla traits now selectable. Source-verified effects: One Handed ToHit -40/+20, Jinxed 50% miss->critical failure, Chem Reliant/Resistant addiction/duration, Good Natured, Skilled/Gifted, Small Frame base Might, Kamikaze base AC, Fast Shot AP/aimed. Bloody Mess is visual-only (`actions.cc:208-235`); Sex Appeal is a flag only because its mechanical effect could not be located (enum only in `trait_defs.h:24`).
- Derived stats are computed by one shared `CharacterCreationRules.derive_stats()` used by creation, CharacterSystem and GameManager. Corrected HP/level `2+EN/2`, HP base `15+ST+2*EN`, AC=AG, healing `max(1,EN/3)`, crit=LK, carry `25+25*ST` (Small Frame -10*BASE ST), melee `max(1,ST-5)`, skill cap 300. SP/level is `5+2*effective INT+Educated*2+Skilled*5-Gifted*5` (0..99) instead of the old wrong `5+INT/2`.
- Perks: progression 3 (+1 Skilled), 37-rank cap; Master Trader added with level 12 / Barter 75 / INT 7 and skill requirement checked. `tests/test_special_fidelity.gd` 81/81 PASS; `scripts/tests/test_character_creation.gd` 13/13 PASS.
- Barter: reaction modifier split from dialogue `barter_mod` using vanilla thresholds (>10 -15, >-10 0, else +25); party-best Barter includes the player (index 0) plus active visible companions (`party_member.cc:1182`); non-vanilla `max(1, barter)` removed; NPC exports `trade_barter_mod`/`reaction_value`, trade UI applies them, and real `set_barter_mod` caller exists via DialogueConsequence and dialogue action. Save wrapper persists both modifiers and remains backward compatible. `scripts/tests/test_trade.gd` 19/19 PASS.
- Full regression: all 16 Godot scripts EXIT=0, zero assertion failures (pre-existing 6 non-fatal engine notices only); playthrough STEPS=19 FAILURES=0; save/load CHECKS=21; campaign CHECKS=53; UI 67/82 checks; Python 2 ALL TESTS PASSED + pytest 9 passed (8 Pillow warnings).
- Docs updated: `docs/FALLOUT2_FIDELITY_MATRIX.md`, `docs/NEXT_ACTIONS.md`, `docs/DEVELOPMENT_HISTORY.md`, `docs/RELEASE_1.0_INTEGRATION_REPORT.md`, `PROJECT_STATE.md`. QA logs: `C:\Users\rf24k\AppData\Local\Temp\opencode\M01692_TASK_A_QA.txt` and `M01692_TASK_B_QA.txt`.
- Unresolved blockers: exact age modifiers (licensed age module absent), Sex Appeal mechanical effect, full Fallout 2 critical/called-shot tables. Android APK was NOT rebuilt for m01692; the existing signed APK still reflects m01691 only.
- PR #39 stays OPEN and is not merged. Untracked user files `commit_msg.txt`, `fix_combat.py`, `fix_combat2.py` preserved.

## m01693 — Vanilla fidelity closure + Android rebuild (2026-12-10)

Продолжение ветки `release/1.0-integration` после m01692 (HEAD инспекции `d27a21b`).

- **Age 16–35**: `MIN_AGE=16`, `MAX_AGE=35` (`character_creation.gd`), строгая валидация создания; clamp старых сейвов при загрузке в GameManager и CharacterSystem. Age→SPECIAL модификаторов нет в источниках — не изобретены (BLOCKED).
- **Finesse**: +10 crit chance (было) + `dr += 30` только для атакующего-игрока и только в не-bypass ветке (`combat_system.gd` `_attacker_has_finesse`, DAM_BYPASS → DT/DR 20% без Finesse; combat.cc:4530-4542, ammo DR после Finesse :4579).
- **Jinxed**: player-scoped (`_player_has_jinxed`, combat.cc:3856-3862): промах ЛЮБОГО атакующего с 50% апгрейдится в CRITICAL_FAILURE, если выбрал игрок; собственный jinxed NPC не срабатывает.
- **Critical tables**: `data/critical_hits.json` регенерирован из combat.cc — 19 kill types × 9 локаций × 6 эффектов, player table, `critical_failure_table` 7×5 (`_apply_critical_failure`). Called shots: ванильные acc_mod (HEAD −40 … EYES −60), dmg_mult 1.0; legacy non-crit body-part эффекты помечены в коде как НЕ ванильные.
- **Chems**: реальная система в Inventory (`use_chem`/`advance_chem_time`): Chem Resistant длительность ×0.5, шанс зависимости Reliant ×2 / Resistant ÷2 (int), withdrawal 10080 → Reliant 5040; withdrawal стартует по истечении эффекта; save/load `active_chems`/`chem_addictions`. Новый `test_chems.gd` 10/10.
- **Sex Appeal**: числовых модификаторов нет ни в C++ (только enum trait_defs.h:24), ни в 1443 локальных .int — статус BLOCKED, коэффициент не изобретён.
- **Bloody Mess**: только флаг `bloody_mess_visual`; альтернативной death-анимации в проекте нет — PARTIAL, не выдаётся за готовое.
- **UI QA**: тест усилен до инстанцирования сцен: `CHECKS=1085 PASS=1068 FAIL=0 SKIP=17` (SKIP: 15 вложенных %Name + 2 safe-area headless). Найденные и исправленные дефекты: CoverSystem Node→Node2D в combat.tscn; called_shot_panel Button→BaseButton; combat_hud Label→RichTextLabel; quest_log пути MainContainer/ScrollContainer2, Button.alignment, RichTextLabel для bbcode.
- **Регрессия**: 17 Godot-скриптов EXIT=0 без assertion failures (special 81, creation 17, trade 19, chems 10, critical 29, ap 36, dtdr 42, playthrough 19/19, save/load 21, campaign 53, UI 1085); Python: item DB + combat damage ALL TESTS PASSED, pytest 9 passed. Остаточные engine-notices (resources still in use) — не падения.
- **APK**: `builds/android/Fallout2_Reborn_Mobile_Release_m01693.apk`, 185,727,363 B, SHA256 `14CB07AF9D2D9F88EC82C30E977A341E33E92E438E560FD3ED1A7046078E9403`, apksigner v2+v3, cert SHA-256 `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`, package `com.example.wastelandrpgprototype` 1.0.0/1, ABI arm64-v8a/armeabi-v7a/x86/x86_64. Устройство: см. Android QA в отчёте m01693 (install/launch/logcat; визуальная проверка честно фиксируется отдельно).


## m01694 — Mobile UI closure + Android rebuild (2026-12-12)

Продолжение ветки `release/1.0-integration` после m01693 (HEAD `3fd3fcf`).

- **Pause menu**: `scripts/ui/pause_menu.gd` + `scenes/ui/pause_menu.tscn` (CanvasLayer, PROCESS_MODE_ALWAYS, слой 50): Продолжить / Сохранить / Журнал заданий / Настройки / Главное меню; сохранение через `EventBus.save_requested(0)`; возврат восстанавливает предыдущее состояние GameManager.
- **Options**: `scripts/ui/options_menu.gd` + сцена: громкость −40..0 дБ и переключатель touch-управления; настройки сохраняются в `user://settings.cfg` (`scripts/core/game_settings.gd`); доступны из главного меню и из паузы.
- **Map overlay**: `scripts/ui/map_overlay.gd` + сцена: список локаций из CampaignLoader только для чтения, без fast travel.
- **Quest log** теперь доступен из паузы (сцена `scenes/ui/quest_log.tscn` инстанцируется из `pause_menu.gd`).
- **Android back / ui_cancel** открывает паузу вместо выхода из приложения (`scripts/entities/player.gd`, `_unhandled_input`).
- **CombatUI**: GameManager инстанцирует реальную сцену `res://scenes/ui/combat_ui.tscn` на время боя и скрывает вне боя; исправлена runtime-ошибка `Nonexistent function 'hide_combat' in base 'bool'`.
- **Удалён debug-мусор** из `scripts/ui/main_menu.gd` (запись `user://mainmenu_debug.txt`, печать каждого касания).
- **Тесты**: новый `scripts/tests/test_pause_options.gd` 71 проверка ALL PASS; UI layout `CHECKS=1167 PASS=1150 FAIL=0 SKIP=17`; mobile controls 54 проверки; playthrough 19/19; 18 Godot-скриптов `OVERALL_SCRIPT_FAILURES=0`; Python item DB/combat damage ALL TESTS PASSED; pytest 9 passed.
- **APK**: `builds/android/Fallout2_Reborn_Mobile_Release_m01694.apk`, 185 765 727 B, SHA256 `88791D252EF52B3B7D1085F353818DEC72DA52AE425B018ED9D5B827FFC36038`, apksigner v2+v3, cert SHA-256 `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`, package `com.example.wastelandrpgprototype` 1.0.0/1, ABI arm64-v8a/armeabi-v7a/x86/x86_64.
- **Android QA**: установка/запуск/logcat на `emulator-5554` подтверждены, без SCRIPT ERROR. Визуальная проверка НЕ подтверждена: Vulkan Mobile на llvmpipe падает с `Couldn't present to Vulkan queue (VkResult error 5)`; QA-сборка с GL Compatibility (временный `renderer/rendering_method.mobile="gl_compatibility"`, затем откат) даёт только серый clear color из-за `SceneShaderGLES3/CanvasShaderGLES3: Program linking failed` в GLES-трансляторе эмулятора. Ни один скриншот не выдан за визуальный PASS.


## m01695 — Упаковка данных кампании в APK + 16 Traits в UI (2026-12-12)

Продолжение ветки `release/1.0-integration` после m01694 (HEAD `c9f5bd5`).

- **16 Traits в UI**: `scripts/ui/character_creation_ui.gd` `TRAIT_ORDER` содержал только 10 черт; добавлены `one_handed`, `jinxed`, `chem_reliant`, `chem_resistant`, `bloody_mess`, `sex_appeal` (теперь все 16, как в `TRAIT_DEFS`).
- **Данные кампании в APK (локально)**: 7 JSON из `.local/generated` скопированы в gitignored `licensed_data/generated/`; `export_presets.cfg` Android Release получил `include_filter="licensed_data/generated/*.json"`; `scripts/campaign/campaign_loader.gd` теперь перебирает `res://.local/generated/` → `res://licensed_data/generated/` → `user://fallout2_data/`; `.gitignore` дополнен `licensed_data/`. Лицензионные данные в git не попадают; APK, содержащий их, нельзя публиковать.
- **Проверка загрузчика на desktop**: probe показал одинаковый summary для `.local` и `licensed_data`: items 492, critters 483, quests 113, locations 80, maps 171, dialogues 801, errors 0.
- **APK**: `builds/android/Fallout2_Reborn_Mobile_Release_m01695.apk`, 185 823 860 B, SHA256 `2A48F45B9ED1079FDE78D61870C94EF04AC70EEDB5578D7E8218F861AAE0FC81`, apksigner v2+v3, cert SHA-256 `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`, package `com.example.wastelandrpgprototype` 1.0.0/1, ABI arm64-v8a/armeabi-v7a/x86/x86_64; внутри zip 7 записей `assets/licensed_data/generated/*.json`.
- **Android QA**: APK установлен (`adb install -r` Success) и запускается на `emulator-5554`; logcat: Godot 4.7.2, ItemDatabase 88 items, CombatSystem 19 kill types, DialogueManager connected, без SCRIPT ERROR. Интерактивная/визуальная проверка НЕ подтверждена: на llvmpipe повторяется `ERROR: Couldn't present to Vulkan queue (VkResult error 5)`, приложение замирает (подряд идущие скриншоты идентичны, capture чёрный).
- **Регрессия**: 18 Godot-скриптов `OVERALL_SCRIPT_FAILURES=0`; Python item DB/combat damage ALL TESTS PASSED; pytest 9 passed.


## m01695a — Android package name fix (2026-12-12)

- `export_presets.cfg`: Godot-3 ключ `android/package` заменён на Godot-4 `package/unique_name="asia.go24.wastelandprototype"` + `package/name="RADZONE"` во всех 3 пресетах; APK теперь действительно `asia.go24.wastelandprototype` (раньше Godot 4 игнорировал ключ и собирал `com.example.wastelandrpgprototype`).
- APK: `builds/android/Fallout2_Reborn_Mobile_Release_AndroidPackageFix.apk`, 185 819 607 B, SHA256 `113C01F285C8B6E1EBC3FD5CBDB4F0A86FB1A95242B9CAB18B1AFADBD6B84EED`, apksigner v2+v3, cert SHA-256 `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`, package `asia.go24.wastelandprototype` 1.0.0/1, minSdk 24/targetSdk 36, ABI arm64-v8a/armeabi-v7a/x86/x86_64; внутри 7 записей `assets/licensed_data/generated/*.json` (только личное использование, не распространять).
- Android QA: новый package установлен на `emulator-5554`, запуск без SCRIPT ERROR; кадр по-прежнему не представляется (`Couldn't present to Vulkan queue (VkResult error 5)` на Vulkan/llvmpipe и SwiftShader) → интерактивный/визуальный QA НЕ подтверждён. Установленный на устройстве APK выкачан и проверен: 7 записей licensed_data.
- Урок: после `git restore -- .godot/` экспорт теряет packaged-данные из-за устаревшего кэша — перед пересборкой нужен `godot --headless --path . --import`.
- Регрессия после правки: playthrough 19/19, creation 17, trade 19, UI layout 1242 проверки, save/load 21, campaign PASS, special fidelity 81/81.


## m01695b — сгенерированные SFX и иконки приложения (2026-12-12)

- Сгенерированы WAV-SFX процедурным синтезом (собственный код, не лицензионные данные): `assets/audio/sfx/ui_click.wav`, `ui_confirm.wav`, `gunshot.wav`, `pickup.wav` (+ `.import`).
- `scripts/core/audio_manager.gd` (autoload `AudioManager`): пул из 8 `AudioStreamPlayer`, автоподключение клика ко всем `BaseButton` через `node_added`, API `play(name)` / `has_sound(name)`; выстрел в `combat_system.gd` (`_perform_attack`, `_perform_called_shot` через `/root/AudioManager`).
- Сгенерированы отсутствовавшие иконки, на которые уже ссылались пресеты: `icon.png` (512×512), `icon_foreground.png` (432×432), `icon_background.png` (432×432) — процедурный радиационный трилистник.
- Новый тест `scripts/tests/test_audio_manager.gd`: 16/16 PASS.
- Регрессия: playthrough 19/19, creation 17, trade 19, UI layout 1242 проверки, save/load 21, campaign PASS, special fidelity 81/81.
- Финальный APK m01695b: `builds/android/Fallout2_Reborn_Mobile_Release_m01695b.apk`, 186 066 559 B, SHA256 `438CF68A1E4DE4FB1C5597D72BA4199F0C2D4D74925931F257F34895EC373CB1`, package `asia.go24.wastelandprototype` 1.0.0/1, v2+v3, 7 записей licensed_data, 8 аудио-записей; НЕ распространять (лицензионные данные).


## m01696 — ребрендинг RADZONE (2026-12-12)

- Игра переименована в RADZONE: `project.godot` `config/name="RADZONE"`, `application/identifier="asia.go24.radzone"`, Android-пресеты `package/unique_name="asia.go24.radzone"`, `package/name="RADZONE"`.
- GitHub-репозиторий переименован в `rf24kja/RADZONE`.
- Лицензионные данные Fallout 2 исключены из Android-сборки: `exclude_filter` содержит `licensed_data/**`; APK RADZONE не содержит чужих данных. Игра читает их только из `user://fallout2_data/` (импорт пользователем из своей копии игры).
- Оригинальные звуки/данные Fallout 2 не входят в распространяемую сборку; ACM-декодер — инструмент для локального использования владельцем копии.


## m01695c — RADZONE: ребрендинг, чистая сборка и оригинальные звуки (2026-12-12)

- Игра и репозиторий переименованы в RADZONE: `config/name="RADZONE"`, `application/identifier="asia.go24.radzone"`, пресеты `package/unique_name="asia.go24.radzone"`, `package/name="RADZONE"`; GitHub `rf24kja/RADZONE`, PR #39 сохранён.
- Лицензионные данные Fallout 2 не входят в сборку: `licensed_data/**` в `exclude_filter` всех трёх пресетов, локальный `licensed_data/.gdignore`, `include_filter=""`. Проверено: в RADZONE APK 0 записей licensed_data.
- RADZONE APK: `builds/android/RADZONE_Release_1.0.apk`, 186 012 679 B, SHA256 `0F84C02DEF23FE2C1022B14709B21AFCACBA6D7E94406588ED9D7FC3A37E954E`, package `asia.go24.radzone`, label RADZONE, v2+v3, 4 ABI.
- Оригинальные звуки Fallout 2 подключаются локально: `scripts/tools/acm_to_wav.py` конвертирует `.ACM` → WAV (1361/1361), `AudioManager` ищет ICSXXXX1/IACCUXX1/PISTOL/IPICKUP1 в `licensed_data/generated/sound/SFX/` или `user://fallout2_data/sound/SFX/` с фолбэком на сгенерированные SFX.
- Регрессия: playthrough 19/19, creation 17, trade 19, UI layout 1242, save/load 21, campaign PASS, audio 16/16, special fidelity 81/81.


## Issue #7 — видимое оружие и броня на персонаже (2026-12-12)

- `scripts/entities/character_visual.gd`: маппинг `ARMOR_VISUALS` (item_id → {tier, anim}) для 13 надетых предметов, `DIR_FRAMES` (порядок кадров armor-атласа S,SW,W,NW,N,NE,E,SE), `WEAPON_SPRITE_PATHS` на все 25 оружий, `WEAPON_HAND_OFFSETS` (первое приближение), `set_armor_item()`, `_sync_armor_frame()`, `_sync_weapon_animation()`, `_apply_weapon_anchor()`; helmet-слой очищается (helmet-арта нет); `set_direction()` синхронизирует броню, оружие и якорь.
- `scripts/entities/player.gd`: `/root/Inventory` сигналы `item_equipped`/`item_unequipped` подключены к `_on_equipment_changed` (ранее dead code).
- Исправлен скрытый дефект: weapon/armor `.tres` были в legacy-формате словаря `animations = {...}`; Godot 4.7 молча игнорирует его → `SpriteFrames.get_animation_names()` пуст, оружие/броня никогда не анимировались. Инструмент `scripts/tools/fix_weapon_sprite_frames.gd` пересобрал 25 оружий (8 анимаций), 4 armor tier (3/2/2/2) и production_pistol_rev2; остался битым только неиспользуемый production_pistol_candidate (битый путь атласа).
- Удалён `assets/weapons/production_pistol_candidate_rev2/.gdignore` (арт стал доступен проекту).
- Новый тест `tests/test_character_visual.gd`: 121/121 PASS (25 оружий × 8 направлений, unarmed, armor mapping, кадры направлений, helmet, якоря, z-order).
- Полная регрессия: 17 Godot-скриптов EXIT=0, playthrough 19/19, UI layout 1242, save/load 21, campaign PASS, special fidelity 81/81; Python: ALL TESTS PASSED ×2, pytest 9 passed.
- Не завершено по acceptance criteria issue #7: NPC/companion визуалы, distinct adult/elder/child rigs, реальные Android-скриншоты (эмулятор не даёт кадр: Vulkan present error 5).


## Issue #7 — разнообразие NPC (2026-12-12)

- `scripts/entities/npc.gd`: `appearance_seed` (-1 = от позиции в мире), палитра `APPEARANCE_TINTS` (5 оттенков), масштаб 0.94-1.06, геттеры `get_appearance_seed/tint/scale`; детерминированно: один seed → один облик.
- Новый тест `tests/test_npc_visual_variety.gd`: 37/37 PASS (10 NPC → ≥3 оттенка и ≥8 сигнатур, детерминизм по seed и по позиции).
- Осталось по issue #7: отдельные rig-семейства (elder/child) требуют нового арта; Android-скриншоты заблокированы (Vulkan present error 5).


## m01695d — пиксельная проверка якорей оружия (2026-12-12)

- Временный offscreen-захват CharacterVisual (640×480, 48 PNG) для 3 оружий × 8 направлений (bare/armed).
- Измерения: bbox персонажа ≈ (292,270)-(348,332); bbox оружия всегда пересекается с bbox персонажа; центры пистолета и ножа в пределах ~20 px от центра тела; для E/W оружие зеркалится согласованно; винтовка выходит за тело (ожидаемо для длинного ствола).
- `WEAPON_HAND_OFFSETS` остаются первым приближением: ручная (Android) визуальная проверка невозможна (Vulkan present error 5), точная сверка с кистью требует арта кисти.


## m01695e — радиационная система (2026-12-12)

- Новый `scripts/systems/radiation_system.gd` (`RadiationSystem`): пороги уровней (99/199/399/599/999), таблица штрафов на 8 эффектов (STR/PER/EN/CH/INT/AG/HP/Healing), END-модификаторы {2,0,−2,−4,−6,−8}, бросок `statRoll` 1..10, повышение уровня при провале — по `fallout2-ce src/critter.cc:507-522,566-612` и `stat.cc:708-722`.
- `scripts/systems/character_system.gd`: `add_radiation()`, `heal_radiation()` (clamp ≥ 0), `get_radiation_level()`, `get_radiation_penalties()`, `is_radiation_fatal()`; штрафы применяются к эффективным SPECIAL только для расчёта навыков и производных (базовый SPECIAL не меняется), HP и healing берутся из необлучённых статов с явным штрафом (без двойного учёта).
- `scripts/ui/inventory_ui.gd`: stub `reduce_rad` подключён к `CharacterSystem.heal_radiation(amount)`.
- Новый тест `tests/test_radiation.gd`: 44 проверки, `RESULT: ALL PASS`.
- Регрессия: 11 Godot-скриптов ALL PASS (playthrough 19/19, creation 17, trade 19, UI layout 1242, save/load 21, campaign PASS, audio 16, special fidelity 81, character_visual 121, npc variety 37, radiation 44); Python: ALL TESTS PASSED.
- Известное поведение: carry weight считается от базового Strength (правило Small Frame) и радиацией не меняется.


## Death flow (2026-12-12)

- `GameManager`: сигнал `player_died`, методы `check_player_death()`, `apply_player_damage(amount)`, `is_player_dead()`, `load_last_save()`, `_clear_death_state()`; смерть при `hp <= 0` или фатальной радиации (`critter.cc:598-612`); загрузка сохранения сбрасывает состояние смерти.
- `DeathScreen` (`scripts/ui/death_screen.gd`, кодовая CanvasLayer, `PROCESS_MODE_ALWAYS`): «YOU HAVE DIED», кнопки Load Last Save / Main Menu; дерево ставится на паузу.
- `CharacterSystem`: новый сигнал `radiation_changed(rads)` → `GameManager` проверяет смерть.
- `tests/test_player_death.gd`: 18/18 PASS; регрессия 12 Godot-скриптов ALL PASS; Python green.
- `.godot/` игнорируется git: после `git restore -- .godot/` обязателен `godot --headless --path . --import` (пересборка global class cache), иначе `class_name` вроде `RadiationSystem` не разрешается.


## Player as combatant (2026-12-12)

- `GameManager.start_combat()` теперь всегда включает игрока: если в списке нет combatant с team "player", добавляется `build_player_combatant()` (id "player", hp/ap из `player_data`, stats из `effective_special`, skills, traits, экипированное оружие/броня из Inventory).
- `CombatSystem._sync_player_target_hp(target)`: урон по игроку в `_perform_attack`/`_perform_called_shot` пишется в `GameManager.player_data.hp` и вызывает `check_player_death()` (death flow).
- `tests/test_player_combat.gd`: 11/11 PASS; регрессия 13 Godot-скриптов ALL PASS.


## Weapon data mapping for combatants (2026-12-12)

- `GameManager.build_combat_weapon(item)`: item-database поля → поля, которые читает `CombatSystem` (`skill_required` → `skill`, `crit_chance_bonus` → `crit_chance`, `damage_type` строка → `DamageType` enum `COMBAT_DAMAGE_TYPES` NORMAL 0/LASER 1/FIRE 2/PLASMA 3/ELECTRICAL 4/EXPLOSIVE 5/MELEE 6, патроны из `default_ammo`/`magazine_capacity`).
- `build_player_combatant()` использует маппинг для экипированного оружия; armor по-прежнему передаётся как `damage_resistance`/`damage_threshold` (D-4 PARTIAL для брони).
- `tests/test_player_combat.gd`: 18/18 PASS; playthrough 19/19, death 18/18.


## World combat trigger (2026-12-12)

- `scripts/entities/npc.gd`: NPC регистрируется в группе `npcs`; добавлены экспортируемые боевые поля `combat_hp` (20), `combat_skill` (40), `combat_stats` (SPECIAL 5) и `build_combatant()` по схеме участника `CombatSystem` (id `npc_<name>`, team "enemy", AP = 5 + AG/2).
- `scripts/entities/player.gd`: кнопка Attack вне боя вызывает `_try_world_attack()` — ближайший NPC в радиусе `WORLD_ATTACK_RANGE` (100 px) становится целью боя через `GameManager.start_combat`; по `CombatSystem.combat_ended` при победе игрока NPC удаляется из мира (`_on_world_combat_ended`).
- `tests/test_player_combat.gd`: 29/29 PASS, включая сквозной сценарий на реальной сцене `scenes/world/test_map.tscn` (атака → бой из 2 участников → смерть врага → victor "player" → NPC удалён).
- Ограничение: боевые параметры NPC — явные дефолты (прототипные данные криттеров пока не подключены к мировым NPC).


## Mobile attack without target (2026-12-12)

- `CombatSystem._perform_player_action_internal`: если кнопка Attack шлёт `perform_player_action("attack")` без `target_id`, цель теперь берётся автоматически — ближайший живой враг `_find_nearest_enemy(actor_id)` (та же логика, что у AI). Аналогично для `called_shot`.
- `start_combat()` гарантирует поле `position` (Vector2.ZERO по умолчанию) у каждого участника: `_find_nearest_enemy` и `_perform_move` больше не падают на бойцах без позиции.
- `tests/test_player_combat.gd`: 32/32 PASS (включая «mobile attack without target executes»).
- Регрессия: 13 Godot-скриптов ALL PASS, 2 Python-сьюта OK.


## m01695g — Боеприпасы и ремонт Python-тестов (2026-12-13)

- Боеприпасы: выстрел (`_perform_attack`, `_perform_called_shot`) тратит патрон из магазина; пустой магазин блокирует атаку до списания AP; burst тратит `burst_shots`.
- Перезарядка (`_perform_reload`): игрок восполняет магазин из реального инвентаря (`/root/Inventory`, `remove_item`), при отсутствии патронов — отказ без списания AP. Ограничение: у NPC нет инвентаря, магазин им по-прежнему пополняется бесплатно до появления NPC-инвентарей.
- Тест `tests/test_player_combat.gd`: +10 проверок (расход патронов, блок пустого магазина без AP, перезарядка из инвентаря, расход патронов в инвентаре) → 42/42 PASS.
- Ремонт Python-тестов (падали до этого не из-за игры): `scripts/test_sf_headless.py` переписан на SceneTree-скрипт (`--script`, Godot 4 API `get_frame_count(anim)`) и оформлен как pytest-тест; в `scripts/test_combat_damage.py` хелпер `test_case` переименован в `check_case`, чтобы pytest не собирал его как тест. Все 6 Python-файлов: 20 passed.
- Регрессия: 24 Godot-теста ALL PASS (playthrough 19/19, creation 17, trade 19, UI 1242, save/load 21, campaign, audio 16/16, special 81/81, player combat 42/42, death 18/18, character visual 121, radiation, xp, ap, dtdr, npc visual 37, critical 29).


## m01695h — Безоружный бой и гарантированный конец хода ИИ (2026-12-13)

- Безоружный актор больше не проваливает атаку: при пустом слоте оружия `_unarmed_weapon()` даёт кулачный профиль (урон 1–2 + melee-бонус: `derived.melee_damage` игрока или `max(1, ST−5)` из stats NPC, тип MELEE, AP 3, скилл unarmed). Работает и для игрока без оружия, и для NPC.
- `_ai_take_turn`: ход ИИ теперь гарантированно завершается — при неудачной атаке вызывается `_end_turn()`, а если после успешной атаки осталось ≥5 AP (отложенного `_end_turn` не будет), ход закрывается явно. Раньше безоружный NPC мог навсегда застопорить бой.
- Тест `tests/test_player_combat.gd`: +2 проверки (безоружный NPC наносит урон; ход ИИ продвигается) → 44/44 PASS.
- Регрессия: все 24 Godot-теста зелёные (critical fidelity Passed 29 / Failed 0).


## m01695i — Реальный burst-огонь (2026-12-13)

- `_perform_attack`: разрешение выстрела перестроено в цикл по `burst_rounds` — каждый патрон burst-очереди получает собственный бросок попадания и урон; `burst_rounds = min(burst_shots, current_ammo)` (загруженных патронов не больше, чем тратится). Для одиночного выстрела `burst_rounds = 1`, поведение прежнее.
- Итоговый `result_type` собирается из агрегатов `any_hit`/`any_crit`/`miss_result`; критический провал обрабатывается на первом промахе, как раньше для одиночного выстрела.
- `tests/test_player_combat.gd`: +4 проверки (burst исполняется, тратится `burst_shots` патронов, урон = сумма раундов, списываются только загруженные патроны) → 48/48 PASS. Два `await process_frame` после `force_end_combat()` гасят отложенный `_end_turn` от burst-атаки с малым AP, чтобы он не продвинул следующий бой.
- Регрессия: все 24 Godot-теста зелёные.


## m01695j — Использование предметов в бою (2026-12-13)

- `combat_system.gd` `_perform_use_item`: реальное применение предмета вместо заглушки. Проверки: актор жив, AP ≥ 4, у игрока предмет есть в `/root/Inventory`. Химикаты идут через `Inventory.use_chem` (расход, эффект, зависимость); обычные предметы — через `ItemDatabase.get_item`/`is_usable` и `use_effect`, с расходом одной единицы.
- `_apply_item_use_effect(effect, actor)`: тот же грамматический формат, что в `inventory_ui._apply_use_effect` (`heal_hp:N`, `reduce_rad:N`), но лекарство применяется к участнику боя (`actor.hp` с капом по `max_hp`) и синхронизируется в `GameManager.player_data` через `_sync_player_target_hp` — лечебное зелье не рассинхронизирует бой.
- `combat_system.gd`: публичные `is_in_combat()` и `current_actor_id()`.
- `inventory_ui.gd`: `show_quick_use()` открывает инвентарь (кнопка Use Item в бою раньше молча ничего не делала); `_on_use_pressed` в бою на ходу игрока маршрутизирует предмет через `CombatSystem.perform_player_action("use_item", ...)`, чтобы списывались AP. Вне боя поведение прежнее.
- `tests/test_player_combat.gd`: +3 проверки (лечит участника и player_data, тратит AP и предмет, отсутствующий предмет не тратит AP) → 51/51 PASS. Регрессия: все 24 Godot-теста зелёные.

## m01695k — Инвентарь NPC в бою, перезарядка и лут (2026-12-13)

- `npc.gd`: новые поля `combat_weapon_item` (id предмета оружия) и `combat_inventory` (item_id → количество). `build_combatant()` собирает боевое оружие через `GameManager.build_combat_weapon` и передаёт инвентарь в схему участника боя.
- `game_manager.gd` `build_combat_weapon`: в словарь добавлен `item_id` (нужен для лута).
- `combat_system.gd`: `start_combat` копирует `inventory` в участника; `_perform_reload` для NPC тратит патроны из его инвентаря (пусто → перезарядка не удалась, а не бесплатное пополнение магазина); `_calculate_rewards` при победе игрока собирает лут с тел (переносимые предметы, остаток патронов в магазине, оружие по `item_id`), `GameManager._on_combat_ended` кладёт его в реальный инвентарь; `_check_combat_end` защищён от повторной выдачи награды (guard по `_is_active`).
- `tests/test_player_combat.gd`: +5 проверок (NPC-перезарядка из своего инвентаря, без патронов нельзя, лут патронов с побеждённого NPC, лут оружия, награда выдаётся один раз) → 56/56 PASS. Регрессия: все Godot-тесты зелёные.

## m01695l — Экран level-up: очки навыков и выбор перков (2026-12-13)

- `scripts/ui/level_up_ui.gd` (новый, `class_name LevelUpUI`, `extends CanvasLayer`): весь UI строится кодом, как у character creation. Список навыков с текущими значениями и кнопками «+1»/«+5» (неактивны при 0 очков или значении ≥ 300), секция доступных перков с кнопкой Take, счётчики очков навыков/перков, кнопка Done. Слой 120 и `PROCESS_MODE_ALWAYS` — работает поверх пауза-меню при замороженном дереве.
- Логика не дублируется: кнопки вызывают `CharacterSystem.spend_skill_points` / `acquire_perk`, поэтому ванильные правила (кап навыка 300, требования и ранги перков, лимит очков) остаются в одном месте.
- `game_manager.gd`: `_on_level_up` открывает экран, если есть очки навыков или перков; экран создаётся лениво (`_show_level_up_ui`) и не ломает headless-тесты.
- `pause_menu.gd`: пункт «Level Up (N)» добавляется кодом в пауза-меню и виден только при неистраченных очках — очки можно потратить в любой момент, даже после закрытия экрана.
- `tests/test_level_up.gd` (новый, 19 проверок): открытие, трата очков, блокировки без очков и на капе 300, получение перка, сохранение очков в save data, закрытие, хук GameManager, пункт пауза-меню → 19/19 PASS. Регрессия: все 25 Godot-тест-файлов зелёные.

## m01695m Android Visual Verification Unblocked (2026-12-14)

- Новый Android Release APK: `builds/android/RADZONE_Release_2026-12-14_signed.apk` (188 054 913 B), SHA256 `DB8605C02F828E800A91F386F168B4BE0F10055A616b55a9453AB4EE56A5E33C`, apksigner verify OK, package `asia.go24.radzone` 1.0.0, label RADZONE, 4 ABI (arm64-v8a, armeabi-v7a, x86, x86_64). Godot 4.7.2 не подписывает сам (известный баг) → zipalign + ручной apksigner (keystore `keystore/release.keystore`, alias `***REMOVED***`).
- Причина долгого «чёрного экрана» на Android: в `project.godot` базовый рендерер `gl_compatibility`, но для feature-tag `mobile` действовало значение по умолчанию (Vulkan), а Vulkan-презентация на эмуляторе падает: `ERROR: Couldn't present to Vulkan queue (VkResult error 5)` (и с swiftshader, и с host GPU). Добавлен `renderer/rendering_method.mobile="gl_compatibility"` → игра рендерится на эмуляторе.
- Проверено на эмуляторе (x86_64): главное меню отображается, тап по первому пункту открывает CharacterCreationUI (скриншоты + дерево узлов в logcat). Полный интерактивный проход на Android не выполнен.
- Экспорт хранит проект loose-файлами в `assets/` (без .pck), поэтому renderer-настройку можно проверить прямо в APK (`assets/project.binary`).

## m01695n Quick-Equip из инвентаря (2026-12-14)
- Корневой дефект найден аудитом: `ItemDefinition.equipment_slot` — enum int (EquipmentSlot), но `Inventory.can_equip` сравнивал `str(def.equipment_slot)` ("0", "1", ...) со строковыми именами `EQUIPMENT_SLOT_TYPES` → экипировка всегда отклонялась. Хуже: `item_database.gd` маппил JSON-имена по устаревшей схеме (`WEAPON_RANGED_TWO_HAND`, `WEAPON_RANGED_ONE_HAND`, `ARMOR_HELMET`), поэтому все 46 оружий и 6 шлемов парсились как `WEAPON_MELEE`.
- `item_definition.gd`: новый `static func equipment_slot_name(slot: int) -> String` (единственный правильный способ превратить enum в имя слота).
- `item_database.gd`: маппинг приведён к реальному enum (`WEAPON_MELEE:0, WEAPON_PRIMARY:1, WEAPON_TWO_HANDED:2, ARMOR_BODY:3, ARMOR_HEAD:4`) с легаси-алиасами старых имён.
- `inventory.gd`: `can_equip` использует name-хелпер; добавлены канонические аксессоры `get_equipped_weapon()` (weapon_primary → weapon_secondary) и `get_equipped_armor()` (body).
- `game_manager.gd`: `build_player_combatant()` резолвит надетые инстансы в определения и передаёт оружие через `build_combat_weapon()`, броню — как DT/DR-словари; `build_combat_weapon(item)` принимает и `ItemDefinition`, и `Dictionary` (объект нормализуется через `get_property_list()`).
- `combat_hud.gd` и `combat_ui.gd` больше не угадывают слоты (`weapon_right`, `right_hand`, ...), а читают канонический `get_equipped_weapon()`.
- `inventory_ui.gd`: кнопка Equip/Unequip в DetailsPanel, надетые предметы видны в сетке с меткой «E», `static pick_equip_slot()` (одноручное → обе руки, двуручное → только основная рука, броня → body/head/eyes), экипируется ровно 1 единица из стака.
- `tests/test_inventory_equipment.gd` (новый, 23 проверки): выбор слотов, equip/unequip, целостность стака, обмен оружия, weapon/armor в combatant, пустой combatant → 23/23 PASS. Регрессия: все Godot-тест-файлы зелёные.
## m01695o Сравнение предметов + починка ArmorDefinition (2026-12-14)
- В DetailsPanel инвентаря добавлена строка сравнения выбранного предмета с надетым: урон (средний), AP, дальность, суммарные DR/DT. Логика вынесена в `static build_comparison_text(selected, equipped)` (работает и с `ItemDefinition`, и со словарями) — тестируется без UI.
- Найдено при подключении сравнения: `armor_definition.gd` не компилировался вообще (никем не использовался): `get_total_dr()`/`get_total_dt()` возвращали Dictionary вместо int, а валидация сравнивала Dictionary с числом. Исправлено: суммы по словарям DT/DR и поэлементная проверка 0–100.
- `tests/test_inventory_equipment.gd` расширен до 30 проверок (сравнение урона/AP/дальности/DR/DT, пустое надетое, тот же предмет). Все Godot-тест-файлы зелёные.
## m01695p Менеджер слотов сохранений (2026-12-14)
- `SaveSystem` уже поддерживал 10 слотов (`list_saves`, `delete_save`, метаданные), но UI были доступны только Continue (слот 0) и быстрый Save в паузе. Добавлен `scripts/ui/save_load_ui.gd` (`SaveLoadUI`, CanvasLayer, строится кодом): список всех слотов с именем, уровнем, картой, временем игры и датой; режимы «загрузить»/«сохранить»; двухшаговое подтверждение перезаписи и удаления; безопасные отступы под системные панели Android.
- Сохранение/загрузка идут через `EventBus.save_requested`/`load_requested` → `GameManager` остаётся единственным владельцем состояния.
- Точки входа: кнопка «ЗАГРУЗИТЬ» в главном меню (создаётся кодом после Continue) и кнопки «Сохранить в слот»/«Загрузить слот» в паузе.
- `tests/test_save_load_ui.gd` 30/30: форматирование плейтайма/даты, метаданные из реального файла слота, 10 строк, disabled пустых слотов в режиме загрузки, двухшаговая перезапись (событие не уходит до подтверждения), двухшаговое удаление, сигнал `closed`. Полный прогон 30 тест-файлов зелёный.
## Android interactive QA (эмулятор, 2026-12-14)
- Установленный ранее APK был устаревшим (старая сборка). Собран свежий Debug APK из HEAD; он не устанавливался из-за `resources.arsc` (compressed) — исправлено: распаковка `resources.arsc` в ZIP_STORED, `zipalign -p 4`, повторная подпись `apksigner` debug-ключом. Release-подпись исправлена: Godot хранит секреты keystore в `.godot/export_credentials.cfg`, а не в `export_presets.cfg`; экспорт с env `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD` подписывает release-ключом (см. `scripts/tools/export_android_release.ps1`). Release APK: `builds/android/RADZONE_Release_v1.0.0_signed.apk` 188 130 495 B, SHA256 `4BD074F8F4FA867B1CFA81ABDA8F15EE4CBB3E8FCEF8389779BB5E553213B263`, apksigner v2 OK, сертификат `CN=Fallout 2 Reborn`.
- Главное меню на устройстве рендерится корректно и содержит новую кнопку «ЗАГРУЗИТЬ»; тапы доходят (после тапа по кнопке меню сцена меняется).
- Диагноз (2026-12-14): весь экран (включая главное меню) чёрный из-за драйвера эмулятора: `ERROR: CanvasShaderGLES3: Program linking failed: Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)` на SwiftShader 4.0.0.1 (OpenGL ES 3.0). Логика при этом работает: ENTER на сфокусированной кнопке «НОВАЯ ИГРА» реально открывает CharacterCreationUI (в logcat дерево узлов `CharacterCreationUI/SafeArea/ContentMargin/RootBox/Scroll/Content/...`, `Footer/BackButton/ConfirmButton`). Это ограничение эмулятора, а не дефект сцены создания персонажа; на реальных устройствах лимит юниформ обычно 1024+. Визуальная проверка на этом эмуляторе невозможна, интерактивная — только по логам.
## m01695q Автосейв при переходе + починка death screen (2026-12-14)
- `save_system.gd`: `AUTOSAVE_FILE` ("autosave.save" в `user://saves/`, отдельно от 10 ручных слотов), `autosave(data := {})`, `has_autosave()`, `load_autosave()`, `delete_autosave()`.
- Найдено: кнопки death screen эмитили `load_requested`/`menu_requested`, но никто их не подключал. `game_manager.gd:_show_death_screen()` теперь подключает все три сигнала; добавлена кнопка «Load Autosave» (`autosave_requested` → `_on_death_autosave_requested()`, грузит автосейв, иначе последний ручной слот).
- `campaign_root.gd`: автосейв после успешного перехода между локациями (`_autosave_after_travel()`) — аналог автосейва Fallout 2 при входе на карту.
- Исправлено `delete_save()`/`delete_autosave()`: `DirAccess.remove_absolute()` не разрешает `user://` → удаление через открытый каталог (`_remove_save_file`).
- `tests/test_player_death.gd` расширен до 32 проверок (кнопка, подключение сигналов, хэндлер, round-trip автосейва, перезапись, удаление, отсутствующий файл). Полный прогон 29 тест-файлов: FAILED: 0.
## m01695r Данные мировой карты из CITY.TXT + WORLDMAP.TXT (2026-12-14)
- `scripts/tools/gen_worldmap_data.py` парсит лицензионные `data\CITY.TXT` и `data\WORLDMAP.TXT` (из master.dat) → `licensed_data/generated/worldmap_data.json` (gitignored): 49 area-записей с координатами, 20 плиток мира по 42 ячейки, 76 encounter-таблиц, 110 encounter-групп (криттеры по pid+Ratio, предметы по pid).
- Размер мировой карты 1400x1500 выведен из данных: максимальная координата города 1332x1433, `num_horizontal_tiles=4`, комментарий «7 X 6» в WORLDMAP.TXT; плитка 350x300, ячейка 50x50. Генератор принимает переопределение размеров аргументами.
- `scripts/campaign/worldmap_data.gd` (`WorldmapData`, fail-soft, без данных — пустые коллекции): `area_position()` (запись со start_state=On приоритетна), `cell_at(x,y)` (пиксель→плитка→ячейка), `chance_category_at()` (morning/afternoon/night), `chance_percent()` ([Data]: Frequent=38, Common=22, Uncommon=12, Rare=4), `table_by_code()`, `encounter_group()`, `roll_encounter()` (взвешенный выбор с rng; условия `If(Player(Level)...)`/`If(Global(n)...)` вычисляются при известном контексте, неоценимые пропускаются и считаются в `condition_skipped`), `roll_group_critters()` (pid по Ratio, Dead исключаются по умолчанию).
- Единственный код ячейки без таблицы в исходных данных: `nav_O` (таблица в WORLDMAP.TXT называется `Nav_O`).
- `tests/test_worldmap_data.gd` 42/42: фикстура в user:// (приоритет On-записи, границы пикселей, время суток, гейт по уровню, неизвестное условие, pid-роллы, fail-soft пути) + проверки реальных данных (>=13 городов, сетка 4x5, позиции Den/Arroyo, ячейка Arroyo резолвится в существующую таблицу).
## m01695s Позиции городов в оверлее карты (2026-12-14)
- `WorldmapData.world_size()`: размер карты в оригинальных пикселях из сетки плиток (`tile_columns*tile_width`, `tile_rows*tile_height`) — 1400x1500 для ретайл-данных.
- `scripts/ui/map_overlay.gd`: строки списка локаций дополняются координатами `(x, y)`; над списком появилась схематичная карта `MapCanvas` с маркерами городов (ColorRect 10x10, текущая локация подсвечена, тултип — имя). Чистая раскладка вынесена в `static build_marker_layout(wm, area_size, current_name)` (масштаб из мировых пикселей, отступ 8 px, fail-soft).
- `tests/test_map_overlay_positions.gd` 14/14 (масштаб 1:1 и половина, подсветка текущей, clamp за границей мира, null/пустые данные, крошечный rect); `tests/test_worldmap_data.gd` дополнен проверками `world_size()` → 44/44.
- Переход с карты: `CampaignRoot.travel_to(to_id) -> bool` вынесен из обработчика выходов (`_on_exit_interacted` делегирует), оверлей показывает кнопку «Перейти» у каждой локации; доступность решает `static travel_state(world_map, from_id, to_id)` по тем же правилам `can_travel` графа. `tests/test_map_overlay_positions.gd` 21/21, `scripts/tests/test_pause_options.gd` 71/71.
- Случайные встречи при переходе: `scripts/campaign/worldmap_encounters.gd` (`WorldmapEncounters`) роллит `WorldmapData.roll_encounter` на середине отрезка (фаза дня: новая игра в 8:00, morning 06-11 / afternoon 12-17 / night 18-05), выбирает криттеров группы и строит комбатантов по прототипам (`CritterProtoLoader.build_combat_overrides`); `CampaignRoot._roll_travel_encounter()` после перехода запускает `GameManager.start_combat()`, если бой ещё не идёт. Видимые криттеры встречи выставляются вокруг игрока (`_spawn_encounter_npcs`, до 6, `npc.tscn`, "hostile") и убираются по `combat_ended`; XP за убитых берётся из прототипа (`xp_value` = proto experience, выдаёт GameManager). `area_position()` дополнительно сопоставляет имена без учёта регистра. `tests/test_worldmap_encounters.gd` 45/45.
## m01695t Парсер MAP-файлов + настоящие NPC из данных локаций (2026-12-14)
- `scripts/tools/map_parser.py` (только stdlib): полный разбор оригинального MAP-формата по исходникам fallout2-ce (map.cc / object.cc / proto.cc / scripts.cc) — заголовок 236 B (версии 19/20), global/local vars, квадратные сетки 100x100 на elevation, 5 секций скриптов (extent'ы по 16 записей), объекты с вложенным инвентарём, exit grids; порядок байт определяется автоматически (карты патча из Mac-сборки — big-endian). API: `parse_map(path)` / `parse_map_bytes(data, ...)`.
- Валидация на реальных данных: все 155 карт из `master.dat` (299 755 объектов) и 15 карт патча разбираются без ошибок, declared == parsed, trailing 0.
- `scripts/tools/gen_map_proto_types.py` → `licensed_data/generated/map_proto_types.json` (типы item/scenery прототипов из master.dat; .pro читаются big-endian). `scripts/tools/gen_map_world_content.py` → `licensed_data/generated/map_world_content.json` (155 карт: 2451 криттер, 1856 предметов, 19 693 exit grid).
- `scripts/campaign/map_world_content.gd` (`MapWorldContent`, fail-soft) + `CampaignRoot._populate_location_content()`: при входе в локацию и при переходе спавнятся настоящие `npc.tscn` из MAP-данных (pid, имя/msg_id из `CritterProtoLoader`, позиция из квадратов сетки), лимит 12 на локацию.
- Тесты: `scripts/tools/tests/test_map_parser.py` (7 тестов на синтетической карте: оба порядка байт, сетки, инвентарь, exit grid, ошибки формата) и `tests/test_map_world_content.gd` 28/28. Полный прогон Godot: 33 файла, FAILED: 0; sweep 155 карт: failed 0.

## m01695f ???????? ???????? MAP-???????? ? ???????? (2026-12-14)
- scripts/tests/smoke_campaign_maps.gd (?????? smoke ?? ???????????? ??????): ????? arroyo, travel arroyo->ardead ok, denbus1: 12 critters, 20 items, 36 map exits, exit destinations ??????????, ???????????? ????? ?? exit grid ????????.
- ???????? ????????? ?????????/???????? ?? ??????? build_combatant()/set_item(), ? ?? ?? ?????? ?????.

## m01695g Elevation-фильтрация MAP-контента (2026-12-14)
- LocationScene: signal map_exit_interacted(destination_stem, destination_tile, destination_elevation); маркеры MapExit хранят destination_elevation.
- MapWorldContent: collect_critters/collect_items(location, limit, elevation) - фильтр по этажу MAP (0..2, -1 = все).
- CampaignRoot: _current_elevation (вход по entering.elevation карты, смена по exit grid), спавн криттеров/предметов только текущего этажа; get_current_elevation().
- Тесты: test_map_world_content 35/35, test_location_map_exits 10/10, полный прогон 34 файла FAILED 0.

## m01695h Оверлей мировой карты для переходов между локациями (2026-12-14)
- UPD: у locations.json нет ни одного exit между локациями (exits пустые у всех 80) - без UI игрок не мог покинуть стартовый город.
- scripts/ui/world_map_panel.gd создан (CanvasLayer 118, строится в коде): список всех локаций мирового карты, текущая помечена "◆" и заблокирована, недостижимые disabled с пометкой "далеко"; кнопки высотой 64 px, ScrollContainer, крупная кнопка ЗАКРЫТЬ; сигналы travel_requested(to_id)/closed; API для тестов get_entry_ids()/get_entry_button()/press_entry().
- scenes/campaign/campaign_root.tscn: HUD/WorldMapButton ("КАРТА", над InventoryButton).
- scripts/campaign/campaign_root.gd: панель создаётся в _setup_world_map_panel(), кнопка открывает/закрывает, выбор локации -> travel_to(id) (переход, пересборка сцены, автосейв).
- tests/test_world_map_panel.gd создан: 13/13 (старт скрытой, список, disabled текущей/недостижимых, emit travel_requested, пересборка после перехода, close).
- test_campaign_playable_scene: 28 проверок ALL PASS (панель в кампании, кнопка открывает/закрывает, список не пуст).
- Полный прогон: 35 файлов, FAILED: 0.

## m01695i Стены MAP-карт в локациях (2026-12-14)
- scripts/tools/gen_map_world_content.py: WALL-объекты (pid type 3) собираются и сливаются в горизонтальные ряды (wall_runs: {elevation, y, x0, x1}) на карту; статистика "walls" в выводе.
- Регенерация: 155 карт, 60948 wall-рядов, map_world_content.json 6.2 MB.
- scripts/campaign/map_world_content.gd: collect_walls(location, elevation=-1) через общий _collect.
- scripts/campaign/location_scene.gd: set_map_walls(entries) рисует тёмные ColorRect поверх Ground (контейнер "MapWalls", лимит MAX_WALLS 4096), wall_rect(entry, world_size) - геометрия hex-сетки, get_wall_count(). Только визуал: свободный 2D-игрок больше одного гекса, сплошные стены на гекс-сетке потребовали бы по-гексового движения.
- scripts/campaign/campaign_root.gd: set_map_walls(_map_content.collect_walls(loc_data, _current_elevation)) в _populate_location_content.
- Тесты: tests/test_location_walls.gd новый (11/11), test_map_world_content 42/42 (collect_walls + elevation-фильтр), полный прогон 36 файлов FAILED: 0, Python 13 тестов OK.
- Smoke на реальных данных: denbus1 - 12 critters, 20 items, 36 map exits, 1148 wall-рядов (elevation 0).

## m01695j Мировая карта через exit-гриды (2026-12-14)
- scripts/campaign/location_scene.gd: signal map_exit_interacted(..., destination_map: int); константы WORLD_MAP_EXIT (-2), TOWN_MAP_EXIT (-1), NO_MAP_EXIT (-3); is_special_exit(destination_map) (0 и -2 - мировая карта, -1 - городская по правилам map.cc); маркеры и взаимодействие для exit-гридов без резолва в карту, но с особым назначением (label "-> мир" / "-> город"); индекс маркера = индекс в map_exits (исправлен баг: клик по маркеру после пропусков вызывал не тот exit).
- scripts/campaign/campaign_root.gd: _on_map_exit_interacted получает destination_map; _open_special_exit(destination_map) открывает WorldMapPanel для 0/-2 (мировая карта) и -1 (городская карта как fallback).
- Данные: из 19800 exits - 15859 на мировую карту (-2), 1678 на городскую (-1), 2094 резолвятся в карту локации.
- Тесты: tests/test_location_map_exits.gd 16/16 (маркеры особых выходов, метки, эмиссия map-индекса, unresolved 42 не эмитит), test_campaign_playable_scene проверяет открытие оверлея из exit-грида -2 и -1, полный прогон 36 файлов FAILED: 0.
- Smoke: denbus1 - 88 маркеров выходов (было 36).


## m01695k Плитки пола MAP-карт в локациях (2026-12-15)
- scripts/tools/map_parser.py: parse_map/parse_map_bytes(+ with_squares) - сетка квадратов 100x100 читается в result["squares"] {elevation: [tile_id x 10000]}; по умолчанию пропускается как раньше.
- scripts/tools/gen_map_world_content.py: encode_squares() - tile ids упаковываются как big-endian uint16, gzip (не zlib: Godot не умеет zlib-обёртку) и base64; у каждой карты ключ "tiles": {"0": "..."}; map_world_content.json 6.69 MB.
- scripts/campaign/map_world_content.gd: get_tile_ids(map_name, elevation) - base64 -> gzip -> PackedInt32Array (10000), пусто при отсутствии данных.
- scripts/campaign/location_scene.gd: set_map_tiles(tile_ids) - Sprite2D "MapTiles" (Image 100x100 -> ImageTexture, 1 пиксель = 1 гекс, масштаб к размеру карты, z_index -1 над Ground с z_index -2); tile_color(tile_id) - детерминированный цвет по id (FRM-арт недоступен); has_map_tiles().
- scripts/campaign/campaign_root.gd: set_map_tiles(_map_content.get_tile_ids(_current_map_stem, _current_elevation)) в _populate_location_content.
- Тесты: tests/test_location_tiles.gd новый 12/12; test_map_world_content 47/47 (+5 проверок декодирования); полный прогон 37 файлов FAILED: 0; Python 13 OK.
- Smoke: denbus1 - tiles=100x100 из реальных данных.
- Урок: сетка квадратов карты 100x100 (SQUARE_GRID_SIZE), а координаты объектов - 200 (HEX_GRID_WIDTH).
- Коммит: release/1.0-integration (см. git log), PR #39.

## m01695l ??????? ??????? ? HUD ???????? (2026-12-15)

- `scripts/campaign/campaign_root.gd`: Label `LocationLabel` ? HUD (??????? ????? ????) - ??? ??????? + ????? + ?????? ??? > 0; ??????????? ? `_populate_location_content()`.
- `scripts/tests/test_campaign_playable_scene.gd`: +2 ???????? (33 checks ALL PASS).
- ?????? ??????: 37 ??????, FAILED: 0.
- ?????? `3350115`, PR #39 issuecomment-7721713266.
- ???????? ???????? ????????: `artifacts/screenshot_campaign_denbus1.png`.
- ????????-?????????? ????? ? `user://` (?? ???????? ? ??????? APK); `artifacts/**` ???????? ? Android Release. APK ?????????? ?? `c432f16`: 187 516 713 B, SHA256 `519FEC82D5CE826DC2F849ED6B0AF008767A170BD799906205382FCB17E489D2`.


## m01695m Состояние MAP-объектов: поднятые предметы не респавнятся (2026-12-15)

- scripts/tools/gen_map_world_content.py: у записей critters/items/walls/exits появилось поле id (id MAP-объекта).
- scripts/campaign/campaign_root.gd: _map_state ({'<map>': {'looted': {'<object id>': true}}}) живёт в GameManager.world_state (ключ campaign_map_state) - сохраняется и загружается вместе с игрой; _spawn_map_items() пропускает уже поднятые предметы и помечает новые по сигналу picked_up. Закрывает бесконечное дублирование предметов при повторном входе в локацию.
- Новый тест scripts/tests/test_campaign_map_state.gd (8 проверок ALL PASS, включает save/load round-trip).
- Полный прогон: 38 файлов, FAILED: 0; Python 13 тестов OK.


## m01695n HUD: HP и уровень игрока в кампании (2026-12-16)

- scripts/campaign/campaign_root.gd: StatsLabel в HUD (левый нижний угол, якорь PRESET_BOTTOM_LEFT): «HP x/y  Lv N» из GameManager.player_data (player_data - фактическое хранилище HP в кампании: бой и лечение пишут туда); обновление в _process с кэшем текста (у player_data нет сигнала изменений).
- scripts/tests/test_campaign_playable_scene.gd: +2 проверки (HUD/StatsLabel существует, показывает HP) -> 35 проверок ALL PASS.
- Полный прогон: 38 файлов, FAILED: 0.


## m01695o Кампания: позиция восстанавливается после загрузки (2026-12-16)

- scripts/campaign/campaign_root.gd: позиция кампании (локация, карта, высота, координаты игрока) пишется в GameManager.world_state под ключом campaign_position (раз в секунду в _process и перед автосейвом при переходе), а при старте кампании восстанавливается: загрузка сейва больше не возвращает игрока на стартовую карту.
- Новый тест scripts/tests/test_campaign_position_restore.gd (9 проверок ALL PASS, включая save/load round-trip через GameManager).
- Полный прогон: 39 файлов, FAILED: 0; Python 13 тестов OK.


## m01695p Плотность городов + стресс-тест всех локаций (2026-12-16)

- scripts/campaign/campaign_root.gd: MAX_LOCATION_CRITTERS 12 -> 32, MAX_LOCATION_ITEMS 20 -> 64 - города населены заметно плотнее (Den: 32 NPC).
- Новый scripts/tests/test_all_locations_stress.gd: каждая из 80 локаций прогоняется через собственный спавн-путь кампании (_populate_location_content) без встреч и автосейвов; все 67 карт-локаций разворачиваются без ошибок: 988 NPC и 841 предмет.
- Полный прогон: 40 файлов, FAILED: 0; Python 13 тестов OK.


## m01695q Живые города: NPC гуляют у своей точки (2026-12-16)

- scripts/entities/npc.gd: idle-блуждание (wander_enabled/wander_radius 40/wander_speed 22, wander_step(delta) с детерминированным RNG, паузы, анимации walk/idle по направлению); по умолчанию выключено, пауза в бою (CombatSystem.is_in_combat).
- Случайное начальное направление NPC по appearance_seed - толпа больше не смотрит в одну сторону.
- scripts/campaign/campaign_root.gd: MAP-криттеры спавнятся с wander_enabled = true (NPC встреч не гуляют).
- Новый scripts/tests/test_campaign_npc_wander.gd: 6 проверок ALL PASS (движение, радиус, конечность координат, включение в кампании).
- Полный прогон: 41 файл, FAILED: 0; Python 13 тестов OK.
