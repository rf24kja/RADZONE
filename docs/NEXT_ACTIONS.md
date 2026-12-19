# NEXT ACTIONS — RADZONE

> **Актуальная очередь — 2026-12-19.** Источник истины: `C:\Code\REA_FALLOUT\PROJECT_STATE.md`, план: `docs/superpowers/plans/2026-12-17-radzone-1.0.md`. Всё, что ниже блока «Исторический бэклог», устарело (до 2026-12-17).

## Фаза C — завершена (2026-12-18)

| ID | Задача | Статус |
|---|---|---|
| C1 | Ротация ключей, env-подпись Release, ключи пресетов `keystore/*` | ✅ |
| C2 | Чистка истории git (`git filter-repo` 2 прохода, бэкап-bundle, force-push) | ✅ (`docs/SECURITY_INCIDENT_2026-12-18.md`; GitHub GC старых объектов — остаточный риск) |
| C3 | Чистка APK от dev-мусора | ✅ (`art/**` оставлен намеренно — рантайм-иконки) |
| C4 | Единый контракт сборки | ✅ (`Release = .apk`; `.aab` отложен — нужен Gradle-шаблон) |
| C5 | CI (`.github/workflows/ci.yml`, фикстура `tests/fixtures/`) | 🟡 черновик закоммичен: только job тестов; smoke/Python и фикстуры — нет |
| C6 | Документация и лицензия | ✅ (+ `docs/IP_REGISTRY.md` в A1) |
| C7 | Быстрые баги + `GameLog` + `test_save_system.gd` | ✅ |

## Фаза A

| ID | Задача | Статус |
|---|---|---|
| A1 | IP-очистка (канон имён, `IP_REGISTRY.md`, `test_ip_hygiene.gd`, видимая ошибка кампании, аудио) | ✅ выполнено в рабочем дереве 2026-12-19, коммит/пуш — финальный шаг; `BRANDING_AND_IP.md` пункты 3–5 (свой арт/контент/юр. проверка) — открыты |
| A2 | Контент 1.0 (×10–20): 10–15 хабов, 60–80 карт, 80–120 квестов, 200–300 диалогов, 150–250 NPC, 40–60 ч | ⏳ следующая |
| A3–A7 | По плану (`docs/superpowers/plans/2026-12-17-radzone-1.0.md`) | ⏳ |

Ближайшие действия: (1) закоммитить и запушить A1 в `origin/release/1.0-integration`; (2) пересобрать QA/Release APK и проверить подписи; (3) старт A2 по плану.

---
# Исторический бэклог (до 2026-12-17)

**Priority Order**: P0 (Critical) → P1 (High) → P2 (Medium) → P3 (Low)

---

## P0 — Project Integrity & Recovery (Immediate)

| ID | Task | Description | Blocked By | Status |
|----|------|-------------|------------|--------|
| P0-1 | **Validate GitHub Recovery** | Clone repo to fresh dir → run RECOVERY_GUIDE checks → document results | None | ✅ **COMPLETE** |
| P0-2 | **Configure Release Keystore** | Generate local release.keystore → update export_presets.cfg (local) → build Release APK | P0-1 | ✅ **COMPLETE** (manual apksigner workaround) |
| P0-3 | **Verify Release APK** | `apksigner verify` → install on device → test runtime | P0-2 | ✅ **COMPLETE** |

---

**Recovery Test Result (2026-11-09)**: ✅ Fresh clone at `C:\Code\Fallout2_Reborn_Mobile_RecoveryTest` opened in Godot 4.7.2 without parse errors. Main menu loads, ItemDatabase initializes, DialogueManager connects to EventBus. Only expected runtime warning: "InteractionManager: player not found" (scene not loaded in headless check).

**Release Build Result (2026-11-09)**: ✅ `Fallout2_Reborn_Mobile_Release_signed.apk` (124MB) verified with `apksigner`. Signed with release keystore (CN=Fallout 2 Reborn, OU=Development, O=RF24KJA). All 4 architectures included. Note: Godot export still fails to sign release APK directly — manual `apksigner` workaround used.

---

## P1 — Core Fidelity Verification (This Week)

| ID | Task | Description | Blocked By | Status |
|----|------|-------------|------------|--------|
| P1-1 | **Update FIDELITY_MATRIX** | Document REA verification for all P0 systems with evidence | None | ✅ **COMPLETE** |
| P1-2 | **Verify SPECIAL Calculations** | REA analysis of derived stats formulas → compare Godot implementation | P1-1 | ✅ **COMPLETE** (69 tests PASS) |
| P1-3 | **Verify Combat AP Costs** | REA extraction of weapon AP costs → compare Godot combat.gd | P1-1 | ✅ **COMPLETE** (26 tests PASS) |
| P1-4 | **Verify DT/DR Damage** | REA damage formula → compare Godot damage calculation | P1-1 | ✅ **COMPLETE** (25 tests PASS, vanilla-corrected) |
| P1-5 | **Verify Critical Tables** | REA critical hit tables → compare Godot critical system | P1-1 | 🟡 In Progress |

---

## P2 — Gameplay Systems Completion (Next 2 Weeks)

| ID | Task | Description | Blocked By |
|----|------|-------------|------------|
| P2-1 | **Complete Quest System** | Implement quest stages, objectives, world state for Arroyo→Klamath | P1-1 |
| P2-2 | **World Map Travel** | Travel speed, random encounters, location discovery | P2-1 |
| P2-3 | **NPC Schedules/Behavior** | Day/night cycles, faction AI, companion commands | P2-1 |
| P2-4 | **Save/Load Migration** | Version handling, backward compatibility testing | P2-1 |
| P2-5 | **Inventory Polish** | Stack splitting, quick-equip, compare tooltips | P2-1 |
| P2-5a | Quick-equip из инвентаря | ✅ DONE: кнопка Equip/Unequip, показ надетого в сетке, канонические слоты в боевом UI/combatant (`m01695n`) | P2-5 |
| P2-5b | Сравнение предметов | ✅ DONE: строка сравнения с надетым оружием/бронёй в DetailsPanel (`build_comparison_text`) + починен `armor_definition.gd` (`m01695o`) | P2-5 |
| P2-6 | Менеджер слотов сохранений | ✅ DONE: `SaveLoadUI` — 10 слотов, метаданные, загрузка/сохранение/удаление с подтверждением; кнопки в главном меню и паузе (`m01695p`) | P2 |

---

## P3 — Mobile UX & Polish (Ongoing)

| ID | Task | Description | Blocked By |
|----|------|-------------|------------|
| P3-1 | **Touch Combat Controls** | Aimed shot selection, target cycling, AP display | P2-2 |
| P3-2 | **UI Responsiveness** | Safe areas, orientation, text scaling, accessibility | P2-2 |
| P3-3 | **Performance Profile** | 60 FPS target, memory < 500MB, battery optimization | P2-2 |
| P3-4 | **Tutorial/Onboarding** | First-run guidance, control hints | P3-1 |
| P3-5 | **Settings Menu** | Graphics, audio, controls, gameplay options | P3-2 |

---

## P4 — Graphics & Content (After Baseline Stable)

| ID | Task | Description | Blocked By |
|----|------|-------------|------------|
| P4-1 | **Character Animation System** | 8-directional isometric, combat states, transitions | P3-3 |
| P4-2 | **Combat VFX** | Muzzle flash, impact, blood, critical indicators | P4-1 |
| P4-3 | **Environment Art** | Tilesets, props, lighting, weather | P4-1 |
| P4-4 | **New Content** | Weapons, quests, locations, companions | P4-1 |

---

## Current Sprint Focus (Week of 2026-11-10)

### Primary Goal: **Fidelity Verification + Quest System Completion**

```
[✅] P0-1: Clone recovery test (COMPLETE - 2026-11-09)
[✅] P0-2: Release keystore generation + APK build + verify (COMPLETE - manual apksigner workaround)
[✅] P0-3: GitHub sync + LFS migration (COMPLETE - 2026-11-09)
[✅] P1-1: Update FIDELITY_MATRIX with current REA evidence (COMPLETE - 2026-11-10)
[✅] P1-3: Verify Combat AP Costs (COMPLETE - 2026-11-10, 26 tests PASS)
[✅] P1-2: Verify SPECIAL Calculations (COMPLETE - 2026-11-10, 69 tests PASS)
[✅] P1-4: Verify DT/DR Damage (COMPLETE - 2026-11-10, 25 tests PASS, vanilla-corrected)
[ ] P1-5: Verify Critical Tables (2 hrs)
[ ] P2-1: Complete Quest System Arroyo→Klamath (1 week)
```

### Success Criteria for This Sprint
- ✅ Fresh clone builds and runs without manual intervention
- ✅ Release APK installs and passes `apksigner verify`
- ✅ GitHub repository clean (LFS for large binaries, no files > 100MB)
- [ ] FIDELITY_MATRIX documents all P0 system verifications
- [ ] DEVELOPMENT_HISTORY documents major milestones
- [ ] All documentation pushed to GitHub

---

## Commands Reference

```bash
# Quick status check
git status && git log -3 --oneline

# Recovery validation
cd /tmp && git clone https://github.com/rf24kja/RADZONE.git test_recovery && cd test_recovery && godot --path . --check-only

# Build debug APK
godot --headless --export-debug "Android" builds/android/Fallout2_Reborn_Mobile_Debug.apk

# Verify APK
apksigner verify --print-certs builds/android/Fallout2_Reborn_Mobile_Debug.apk

# Install to device
adb install -r builds/android/Fallout2_Reborn_Mobile_Debug.apk

# View logs
adb logcat -s Godot

# Push docs
git add docs/ README.md AGENTS.md && git commit -m "docs: update project documentation" && git push
```

---

## Notes

- **Never skip P0** — recovery must work before new features
- **Fidelity first** — REA verification before implementation
- **One task at a time** — complete verification before moving on
- **Document as you go** — update FIDELITY_MATRIX and PROJECT_STATE immediately
---

## Current — RADZONE Inventory Icons (2026-11-17)

**Done (branch `feature/inventory-radzone-icons`)**
- 7 items mapped to real RADZONE PNGs via `icon_path` (see
  `artifacts/qa/inventory_radzone/README.md` for the mapping and the gap list).
- Fixed `.tscn` `add_theme_*_override(...)` method-call syntax (77 lines, 6 scenes) —
  it silently swallowed the following `[node]` header, so `inventory_ui.tscn` lost 8 of
  17 nodes at load. Regression test `scripts/tests/test_scene_parse_integrity.gd`.
- Fixed inert `anchors_preset` in `scenes/ui/inventory_ui.tscn` (12 nodes) — the panel
  was 0x0 and the clipped grid rendered nothing.
- Fixed `TextureButton.ignore_texture_size` in `scripts/ui/inventory_ui.gd` — icons
  rendered at native resolution and overflowed the grid cell.
- Fixed the stack amount label anchoring (was outside the button).
- Real in-game captures committed under `artifacts/qa/inventory_radzone/`.

**Next actions (priority order)**

| ID | Task | Notes |
|----|------|-------|
| A-1 | **PR + merge `feature/inventory-radzone-icons`** | ✅ PR #36 open: https://github.com/rf24kja/RADZONE/pull/36 (head `a569163`, base `master`). Merge pending owner review |
| A-2 | **Materialise `anchor_*` in the remaining 8 scenes** | ✅ DONE (branch `fix/ui-anchor-presets`, PR #38). 47 nodes across 8 scenes: `ui/called_shot_panel.tscn` (16), `ui/combat_hud.tscn` (10), `ui/combat_ui.tscn` (8), `ui/dialogue_ui.tscn` (4), `ui/quest_log.tscn` (3), `world/test_map.tscn` (4), `entities/npc.tscn` (1), `entities/world_item.tscn` (1). `main_menu.tscn` was verified clean (no inert anchors). Also fixed 26 parent paths in combat_hud/quest_log and added `unique_name_in_owner=true` to 15 nodes in called_shot_panel.tscn. Test `scripts/tests/test_ui_layout_integrity.gd`: CHECKS=72, FAILURES=0, RESULT: ALL PASS. Merge pending owner review: https://github.com/rf24kja/RADZONE/pull/38 |
| A-3 | **Audit `anchors_preset` values against intent** | The preset numbers in the `.tscn` files do not match the offsets' intent; treat them as unreliable and derive anchors from offsets only. |
| A-4 | **Assign the unambiguous remaining RADZONE crops** | `medkit`, `stim_injector`, `pistol`, `pistol_ammo`, `shotgun_shells`, `wrench`, `heavy_revolver`, `compact_submachine_gun`, `scavenged_medicine_bottles`, `patched_leather_coat`, `helmet_with_goggles` — needs an owner decision per crop; do not guess. |
| A-5 | **Resolve the duplicate object** | `wave09_unique/objects/salvaged_surgical_tools.png` and `wave12/objects/surgical_tool_roll_256.png` look identical — one object, two IDs, violating the "one object = one ID" rule. |
| A-6 | **Wave13 preview + QA review** | Check `art/radzone-wave13-settlement-props` preview scene and its QA report; prepare visual evidence for a merge decision. Do NOT merge automatically. |
| A-7 | **Android validation of the inventory** | Real device capture; do not claim Android validation without runtime proof. |

---

## Release 1.0 — Post-Integration Actions (2026-11-24)

| ID | Task | Status |
|----|------|--------|
| R-1 | Attach Android device/emulator → install APK → playthrough smoke test | ✅ APK installs & boots on emulator; 19-step playthrough validated headlessly (`test_full_playthrough.gd` 19/19 PASS). Чёрный ADB-screencap был следствием Vulkan present error 5 (не ограничения захвата) — после GL-фикса кадры видны; полный интерактивный проход на Android не выполнен |
| R-2 | Owner decision: merge PR #36 / #38 / Wave13 review branch | PENDING owner |
| R-3 | Implement virtual joystick + safe-area insets for full mobile control | ✅ DONE (this branch): `scripts/ui/mobile_controls.gd` + `scenes/ui/mobile_controls.tscn`, joystick branch in `player.gd`, test 54/54 PASS. Android on-device validation still pending (R-1). |
| R-4 | Android visual QA of RADZONE draft art (all staged_unapproved) | PARTIAL (2026-12-14): после GL-фикса скриншоты на Android снова возможны; проверены меню и CharacterCreationUI, арт-сцены ещё нет |
| R-5 | Integrate remaining RADZONE categories after art approval | PENDING art approval |

**Release 1.0 status**: integration branch `release/1.0-integration` pushed (`d5370f6`, `092b1ce`); signed APK built with SHA256 `61cca9564075d3cd00ffdc3c6e382804c305106a5530b3f8d814444680bb23ab`; 13 tests green. NOT a final release — runtime playthrough + owner PR decisions pending.


---

## Campaign Engine + Original Data Importer (2026-11-24)

| ID | Task | Status |
|----|------|--------|
| C-1 | Locate original Fallout 2 data locally | ✅ DONE — GOG install `C:\Code\REA_FALLOUT\Fallout2\` (master.dat 333MB, critter.dat 167MB, patch000.dat, 81 MAP .SAV, proto). Extracted to gitignored `.local/`. |
| C-2 | Write DAT/MSG/PRO/MAP importer | ✅ DONE — `tools/fallout2_import/` (dat_reader, msg_parser, pro_parser, map_parser, import_all). `--verify` OK: items 492 / critters 483 / quests 113 / locations 80 / maps 171 / dialogues 801. Output stays in gitignored `.local/generated/`. |
| C-3 | Campaign engine layer (world map, locations, quests, dialogues) | ✅ DONE — `scripts/campaign/` (9 files), `scenes/campaign/campaign_root.tscn`, test 53 checks PASS. Consumes importer JSON via defensive adapter, graceful degradation without licensed data. |
| C-4 | JSON.parse_string Godot 3→4 API bugs | ✅ DONE — `scripts/quest_manager.gd` + `scripts/core/save_system.gd` return Dictionary directly. |
| C-5 | Wire campaign root into main scene / playable loop | ✅ DONE: `game_manager.gd:201` (`current_map = "campaign_root"`) и `game_manager.gd:465` загружают `res://scenes/campaign/campaign_root.tscn`; `campaign_root.gd` создаёт игрока и карту |
| C-6 | Real 19-step playthrough automation | ✅ DONE (2026-12-14) — `scripts/tests/test_full_playthrough.gd` 19/19 PASS, 0 SKIP (реальные утверждения по меню → создание персонажа → мир → бой → торговля → сохранение/загрузка). Единый прогон всех тестов: `scripts/tools/run_all_tests.ps1` (29 файлов, FAILED: 0) |
| C-7 | Rebuild + re-sign APK with new code, SHA256 | ✅ DONE (2026-12-14): `RADZONE_Release_2026-12-14_signed.apk` 188 054 913 B, SHA256 `DB8605C0…A5E33C`, apksigner OK, 4 ABI (m01695m); повторная сборка с release-ключом: `RADZONE_Release_v1.0.0_signed.apk` 188 130 495 B, SHA256 `4BD074F8…132B263`, apksigner OK, сертификат `CN=Fallout 2 Reborn` — подпись требует env `GODOT_ANDROID_KEYSTORE_RELEASE_*` (см. `scripts/tools/export_android_release.ps1`) |
| C-8 | Android emulator install/screenshots/logcat | ✅ DONE (with caveat): install + launch + logcat OK (0 SCRIPT ERROR); ADB screencap remains black due to emulator GPU/compositor capture limitation, not a game defect — visual confirmation via desktop capture `artifacts/qa/campaign_playable_desktop.png`. |
| M1-1 | Full new-game character creation (m01691) | ✅ DONE — commit `9897e08`; creation scene/API, vanilla formulas, save/load, 12/12 test PASS, step 3 of playthrough PASS. |
| M1-2 | Full barter/trade with merchants (m01691) | ✅ DONE — commit `64830b4`; TradeSystem, merchant NPC, two-pane UI, vanilla buy formula, atomic buy/sell, save/load, 15/15 trade tests, step 14 of playthrough PASS. |
| M1-3 | Rebuild + sign + verify new APK, update PR #39 and docs | ✅ DONE — final APK `Fallout2_Reborn_Mobile_Release_Final.apk` (SHA256 `9E7ECF6C...AE0D65`), built after UI-anchor fix, apksigner v2+v3 OK, installed/launched on `emulator-5554` (`pidof` 2605) with no crash; ADB screencap still black so Android visual QA is NOT confirmed. Docs synced; PR #39 stays OPEN, not merged. |

**License note**: original licensed data stays in gitignored `.local/` and is NEVER published to public GitHub. Only Python importer source + synthetic-fixture tests are committed.

## Fallout 2 Fidelity Corrections (m01692, 2026-11-28)

| ID | Task | Status |
|----|------|--------|
| M2-1 | Full 16-trait support + source-verified effects | DONE - missing 6 traits added; Bloody Mess visual-only, Sex Appeal flag only (effect unverified) |
| M2-2 | SPECIAL/derived formulas and single source of truth | DONE - `CharacterCreationRules.derive_stats()` reused by creation/CharacterSystem/GameManager; HP/AP/AC/heal/crit/carry/melee corrected |
| M2-3 | SP/level + perk progression + Master Trader | DONE - source-backed SP formula, 37-rank cap, progression 3(+Skilled), Master Trader at level12/Barter75/INT7 |
| M2-4 | Barter reaction + party-best + real barter_mod caller | DONE - vanilla thresholds, party-best includes player, dialogue/NPC/UI plumbing, save wrapper backward compatible |
| M2-5 | Numeric source-backed tests | DONE - special fidelity 81/81, creation 13/13, trade 19/19, full regression green |
| M2-6 | Docs / PR #39 | DONE - matrix + project docs updated, commits pushed, PR description updated; PR remains OPEN |
| M2-7 | Rebuild signed APK after m01692 | ✅ DONE (2026-12-14): APK пересобран и подписан, см. m01695m / C-7 |

## m01693 — Next actions after vanilla fidelity closure (2026-12-10)

| ID | Задача | Статус |
|---|---|---|
| M3-1 | Age 16–35 + clamp старых сейвов | DONE (creation 17/17) |
| M3-2 | Finesse DR+30 не-bypass, player only | DONE (dtdr 42/42) |
| M3-3 | Jinxed player-scoped для любого атакующего | DONE (critical 29/29) |
| M3-4 | Critical tables 19 типов + player + CF 7×5, called-shot penalties/AP | DONE (critical 29/29, ap 36/36) |
| M3-5 | Chems: addiction/duration/withdrawal + save-load | DONE (chems 10/10) |
| M3-6 | UI QA усилен (1085 проверок), дефекты сцен/hud/quest_log исправлены | DONE (PASS=1068 FAIL=0 SKIP=17) |
| M3-7 | Sex Appeal numeric effect | BLOCKED — нет источника (C++ только enum; 1443 .int пусто). Нужен мануал/скриптовый источник с числом |
| M3-8 | Bloody Mess death animation | DONE (2026-12-14) — `combat_system.gd::last_death_gory` + `_player_has_bloody_mess()`: смерть помечается как кровавая для UI; чисто визуально (vanilla: actions.cc:208-235, без числового бонуса); test_player_combat 58/58 |
| M3-9 | Android visually-verified QA | см. отчёт m01693; install/launch ≠ visual PASS |
| M3-10 | Следующий этап: полная кампания Fallout 2 | план — section I финального отчёта m01693 |


## m01694 — Next actions after mobile UI closure (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| M4-1 | Pause/Options/Map/Quest log доступны в игре | DONE (test_pause_options 71/71) |
| M4-2 | Android back открывает паузу | DONE (player.gd) |
| M4-3 | CombatUI реально инстанцируется в бою | DONE (playthrough 19/19) |
| M4-4 | APK m01694 собран и подписан | DONE (SHA256 в PROJECT_STATE.md) |
| M4-5 | Визуальный QA на Android | PARTIAL (2026-12-14): с `renderer/rendering_method.mobile="gl_compatibility"` игра рендерится на эмуляторе; меню и CharacterCreationUI подтверждены скриншотами и logcat. Полный интерактивный проход не выполнен |
| M4-6 | Лицензионные данные .local в APK / импорт через user://fallout2_data | PENDING — без данных кампания на устройстве пустая |
| M4-7 | Аудио (сейчас есть только громкость в настройках) | ✅ DONE: autoload `AudioManager` + SFX (клик/выстрел), тест 16/16 (`27ce582`) |
| M4-8 | Sex Appeal / Bloody Mess / age-модификаторы | BLOCKED/PARTIAL (см. m01693) |


## m01695 (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| M5-1 | 16 Traits отображаются в создании персонажа (было 10) | DONE (TRAIT_ORDER) |
| M5-2 | Данные кампании упакованы в локальный APK | DONE (`licensed_data/generated`, gitignored) |
| M5-3 | APK m01695 собран и подписан | DONE (SHA256 в PROJECT_STATE.md) |
| M5-4 | Visual/interactive QA на Android | PARTIAL (2026-12-14): см. M4-5 — GL-рендер работает, меню и создание персонажа видны; полный проход не выполнен |
| M5-5 | Аудио, радиация (нет ассетов/данных предметов) | BLOCKED — нет исходных данных |


## m01695a (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| M5a-1 | Android package name = `asia.go24.wastelandprototype` | DONE (Godot 4 ключи `package/unique_name`/`package/name`) |
| M5a-2 | Visual/interactive QA на Android | PARTIAL (2026-12-14): см. M4-5 — GL-рендер работает на эмуляторе |


## m01695b (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| M5b-1 | SFX-ассеты и AudioManager | DONE (4 сгенерированных WAV, автоклик, выстрел) |
| M5b-2 | Иконки приложения (icon/foreground/background) | DONE (процедурные PNG) |
| M5b-3 | Оригинальные звуки Fallout 2 (.ACM) | ✅ DONE: декодер портирован (`scripts/tools/acm_to_wav.py`), 1361 ACM → WAV в `licensed_data/generated/sound/` |


## m01695c (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| M5c-1 | Ребрендинг RADZONE (проект, пресеты, GitHub) | DONE |
| M5c-2 | Чистая сборка без лицензионных данных | DONE (0 записей licensed_data в APK) |
| M5c-3 | Оригинальные SFX Fallout 2 (ACM → WAV) | DONE локально (в сборку не входят) |
| M5c-4 | Визуальный QA на Android | PARTIAL (2026-12-14): см. M4-5 — GL-рендер работает на эмуляторе |


## Issue #7 (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| I7-1 | Видимое оружие/броня игрока, 8 направлений | DONE (121/121 тест) |
| I7-2 | Ремонт legacy SpriteFrames | DONE (25 оружий + 4 armor tier) |
| I7-3 | NPC/companion визуалы, adult/elder/child rigs | PENDING |
| I7-4 | Android-скриншоты | PARTIAL (2026-12-14): скриншоты получены (меню, создание персонажа) после GL-фикса; полный проход не выполнен |
| I2-1 | Issue #2: PNG-мастера v2 | BLOCKED: нужен архив `RADZONE_Visual_Development_v2_2026-11-09.zip` (SHA-256 3e3e7f15…) |

- 2026-12-12: I7-3 обновлён: seed-вариация NPC (tint/scale) DONE с тестом 37/37; distinct rigs (elder/child) PENDING — нужен новый арт.


## m01695e (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| M5e-1 | RadiationSystem по ванильным правилам | DONE (44 проверки) |
| M5e-2 | RadAway/rad-источники в данных | PENDING — в данных нет предметов с reduce_rad и rad-источников |
| M5e-3 | Смерть персонажа от радиации | PARTIAL: death flow игрока реализован; отдельная радиационная смерть не покрыта тестом |


## Death flow (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| D-1 | Смерть при hp <= 0 и фатальной радиации | DONE |
| D-2 | Death screen с загрузкой сохранения и выходом в меню | DONE |
| D-3 | Источники урона игроку в мире (бой) | ✅ DONE: игрок участвует в бою (player combatant, `7b56110`), NPC мира атакуют |


## Player combatant (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| D-3 | Источники урона игроку в мире (бой) | ✅ DONE: игрок участвует в бою (player combatant, `7b56110`), NPC мира атакуют |
| D-4 | Маппинг экипировки в боевые поля combatant | ✅ DONE: Inventory-слоты → `build_player_combatant()` (оружие через `build_combat_weapon`, броня DT/DR), боевой UI читает канонические слоты (`m01695n`) |


## Weapon mapping (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| D-4a | Маппинг оружия в боевые поля combatant | DONE (`build_combat_weapon`) |
| D-4b | Маппинг брони (DT/DR по типам урона) | PARTIAL — передаются `damage_resistance`/`damage_threshold` как есть |


## World combat trigger (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| C-1 | Атака NPC из мира (Attack вне боя) | DONE |
| C-2 | Боевые статы NPC из прототипов криттеров Fallout 2 | ✅ DONE (2026-12-14) — `scripts/tools/dat_extract.py` (DAT v1 reader) + `scripts/tools/proto_parser.py` (critter .pro, layout сверен с fallout2-ce) + `scripts/tools/gen_critter_protos.py` → `licensed_data/generated/critter_protos.json`: 483 прототипа из master.dat, 0 расхождений hp/ap/ac/carry_weight/sequence/healing_rate/critical_chance/melee_damage. Рантайм: `CritterProtoLoader` + `critter_pid`/`critter_msg_id` в `npc.gd::build_combatant()` (fail-soft: без JSON остаются export-фолбэки). `tests/test_critter_proto_loader.gd` 45/45. Осталось: проставить `critter_msg_id`/`critter_pid` в сценах/данных мира, чтобы соответствие реально срабатывало. |


## Mobile attack default target (2026-12-12)

| ID | Задача | Статус |
|---|---|---|
| C-3 | Attack без цели в бою (авто-ближайший враг) | DONE |
| C-4 | Позиции бойцов в start_combat | DONE (default Vector2.ZERO) |


## m01695g (2026-12-13)

| ID | Задача | Статус |
|---|---|---|
| M5g-1 | Расход патронов и перезарядка из инвентаря | DONE (и NPC-перезарядка из своего инвентаря) |
| M5g-2 | Ремонт Python-тестов (sf_headless, combat_damage) | DONE (20 passed) |
| M5g-3 | Инвентари NPC и патроны в бою для них | ✅ DONE (m01695k) |


## m01695h (2026-12-13)

| ID | Задача | Статус |
|---|---|---|
| M5h-1 | Безоружная атака (кулачный fallback) | DONE |
| M5h-2 | Гарантированный конец хода ИИ | DONE |
| M5h-3 | Оружие и инвентарь для NPC мира | ✅ DONE (m01695k) |


## m01695i (2026-12-13)

| ID | Задача | Статус |
|---|---|---|
| M5i-1 | Реальный burst-огонь (несколько раундов за атаку) | DONE |
| M5i-2 | Инвентарь NPC мира (патроны для перезарядки, лут) | ✅ DONE (m01695k) |


## m01695j (2026-12-13)

| ID | Задача | Статус |
|---|---|---|
| M5j-1 | Использование предметов в бою (лечение, химикаты, AP) | DONE |
| M5j-2 | Инвентарь NPC мира (патроны для перезарядки, лут) | ✅ DONE (m01695k) |

## m01695q (2026-12-14)

| ID | Задача | Статус |
|---|---|---|
| M5q-1 | Автосейв при переходе между локациями | DONE |
| M5q-2 | Подключение кнопок death screen (load/autosave/menu) | DONE |
| M5q-3 | Удаление сохранений в user:// (DirAccess) | DONE |

## m01695r (2026-12-14)

| ID | Задача | Статус |
|---|---|---|
| M5r-1 | Данные мировой карты (города, плитки, встречи) из CITY.TXT + WORLDMAP.TXT | ✅ DONE — `scripts/tools/gen_worldmap_data.py` → 49 areas / 20 tiles / 76 tables / 110 groups |
| M5r-2 | Рантайм-адаптер `WorldmapData` + тесты | ✅ DONE — `scripts/campaign/worldmap_data.gd`, `tests/test_worldmap_data.gd` 42/42 |
| M5r-3 | Экран мировой карты: маркеры городов по реальным координатам, переход по графу, случайные встречи | DONE - оверлей карты: координаты городов, схематичная карта-точки, переход по графу и случайные встречи при переходе (`WorldmapEncounters`: ролл по WORLDMAP.TXT на середине отрезка, бой с криттерами по прототипам; `tests/test_worldmap_encounters.gd` 43/43, `tests/test_map_overlay_positions.gd` 21/21) |
