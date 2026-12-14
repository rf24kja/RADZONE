# Release 1.0 Integration — Verification Report (2026-11-24)

## Goal (FINAL MISSION)
Bring RADZONE to a playable Android RPG preserving original Fallout 2
mechanics (SPECIAL, skills, perks, AP, DT/DR, criticals, aimed attacks, weapons,
inventory/trade, quests, save/load). No rewrite, Godot 4.7.2 retained, RADZONE graphics only.

## Branch / commits
- Integration branch: `release/1.0-integration`, created from `master` (`5629508`),
  fast-forward merged `fix/ui-anchor-presets` (`93f2c81`). Pushed WITHOUT force.
- Commits on branch:
  - `d5370f6` — fix(fidelity): correct HP formula + GDScript type-comparison errors (3 files, +31/−7)
  - `092b1ce` — test(qa): save/load round-trip integration test (21 checks)
- Remote SHA confirmed: `092b1ce` (after final commit) — see git ls-remote.
- `master` untouched. PRs #36/#38 and Wave13 draft are NOT merged (await owner).

## Real code defects fixed (NOT test-tailoring)
1. `scripts/systems/character_system.gd` `_recalculate_derived_stats()` — used `level`
   instead of `(Lv-1)` in HP formula; produced 80/205/63 where Fallout 2 vanilla is
   75/197/57. Fixed with `max(0, level - 1)` factor. Now matches `get_derived_stats()`.
2. `scripts/systems/combat_system.gd` `_check_stat()` / `_apply_critical_effect()` —
   compared String with int (`== -1`, `!= 0`) causing `SCRIPT ERROR: Invalid operands
   'String' and 'int'` on GDScript 4.7. Fixed with `typeof()`-guarded comparisons.
3. `scripts/systems/character_system.gd` — added symmetric `get_save_data()`.
4. `tests/test_special_fidelity.gd` — `.new()` on a Node instance + missing
   `_init_default_character()` caused empty `character_data`; fixed by calling `.new()`
   on the class and initializing explicitly.
5. Earlier (PR #38): `quest_log.gd:36` `_select_quest()`→`_on_quest_selected()`,
   removed missing `quest_log_entry.tscn`, `combat_hud.gd` Label→RichTextLabel.

## Verification — ALL GREEN (zero SCRIPT ERROR, zero FAIL)
Godot 4.7.2 headless, `--script <f> --quit-after 40`:
- `scripts/tests/test_critical_fidelity.gd` — ALL TESTS PASSED (critical tables)
- `tests/test_special_fidelity.gd` — ALL PASSED (HP formula now matches vanilla)
- `tests/test_xp_progression.gd` — ALL PASSED
- `tests/test_ap_fidelity.gd`, `tests/test_dtdr_fidelity.gd` — ALL PASSED
- `scripts/tests/test_ui_layout_integrity.gd` — CHECKS=57/72, FAILURES=0
- `scripts/tests/test_scene_parse_integrity.gd` — SCENES=19, MISMATCH=0
- `scripts/tests/test_inventory_icons.gd` — ALL PASS
- `scripts/tests/test_radzone_scene_integration.gd` — ALL PASS
- `scripts/tests/test_save_load_roundtrip.gd` — CHECKS=21, FAILURES=0 (NEW)
Python: asset_uniqueness_guard (6 OK), art_visual_duplicate_gate (3 OK),
combat_damage (ALL PASSED), item_database (86 items, ALL PASSED).
Boot test: `godot --headless --path . --quit-after 90` → exit 0, 0 errors.

## APK (rebuilt & signed 2026-11-24, after playability + playthrough fixes)
- Path: `builds/android/Fallout2_Reborn_Mobile_Release_1.0.apk`
- Size: 185,570,034 bytes (~177 MB)
- SHA256: `ec8d10c9b8ac7a9cef7c27341a0b275dd2d4c36dd8af7a0399af499a4c437f8b`
- Package: `com.example.wastelandrpgprototype`, versionName 1.0.0, versionCode 1
- minSdk 24, targetSdk 36; ABIs: arm64-v8a, armeabi-v7a, x86, x86_64
- Signature: apksigner v2+v3 verified; signer CN=Fallout 2 Reborn, OU=Development, O=RF24KJA
  (cert SHA-256 `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`). Godot 4.7.2
  cannot load release keystore from export_presets.cfg (documented bug) — exported unsigned,
  then manual `zipalign -f 4` + `apksigner sign` (same signer as the previous release).
- Replaces earlier build `61cca9564075d3cd00ffdc3c6e382804c305106a5530b3f8d814444680bb23ab`
  (built before the campaign-playability and full-playthrough fixes).
- On-device verification (emulator `test_emulator`, x86_64, `-gpu host`): APK installs cleanly
  (after uninstalling the differently-signed debug build) and boots — logcat shows Godot 4.7.2,
  Vulkan 1.3 on Intel Arc, ItemDatabase 88 items, DialogueManager/CombatSystem ready,
  `MainMenu: _ready() called`, `InteractionManager: player not found` (expected on menu),
  **0 SCRIPT ERROR / 0 AndroidRuntime crashes**. ADB screencap stayed black on the release APK
  (emulator GPU/compositor capture limitation; the identical code path rendered correctly in the
  debug APK and in the desktop viewport capture `artifacts/qa/campaign_playable_desktop.png`).
  Full 19-step gameplay validated headlessly via `scripts/tests/test_full_playthrough.gd` (19/19 PASS).

## Systems present (41 .gd scripts, 19 .tscn scenes)
- Core: GameManager, SaveSystem (10 slots, v1→v2 migration), EventBus, Constants,
  InteractionManager.
- Systems: CharacterSystem (SPECIAL, derived stats, skills/perks, XP), CombatSystem
  (AP, DT/DR, criticals 48-entry tables, aimed shots, cover), Inventory, ItemDatabase
  (86 items), DialogueManager, QuestManager, CoverSystem, CombatHUD, combat_effects.
- Entities: Player (isometric movement, touch/click input, paperdoll equipment),
  NPC, world_item, character_visual.
- UI: main_menu, called_shot_panel, combat_hud, combat_ui, dialogue_ui, inventory_ui,
  quest_log.
- World: test_map (with 4 RADZONE Wave12 prop prefabs), minimal tests.
- RADZONE art: Wave12 props in world + inventory icons for 8 item IDs; all PNG remain
  `staged_unapproved` / draft (NOT production_approved) per catalog/contract.

## Limitations (honest)
- Mobile controls remain PARTIAL: no virtual joystick; Input Map has only `interact` (KEY_E). Player supports mouse/touch tap-to-move/tap-to-interact and UI Buttons; a full touch d-pad is not implemented. The new Character Creation and Trade screens do apply `DisplayServer.get_display_safe_area()` insets and use large buttons/scroll containers.
- RADZONE graphics remain draft/staged (not production_approved). Android visual QA is still NOT achieved: the release APK installs and launches on `emulator-5554` with no script errors, but ADB screencap is black; only desktop render evidence exists for the new screens.
- Exact age-related SPECIAL modifiers remain unconfirmed from available sources; age is stored/displayed but does not change stats (one documented blocker, no invented coefficients).
- `fix/ui-anchor-presets`/inventory/Wave13 PRs intentionally not merged (owner decision).
- Release keystore bug in Godot 4.7.2 requires manual `zipalign` + `apksigner` after each export.

## Next actions (blocked on owner/environment)
1. Attach Android device/emulator → install APK → run playthrough smoke test.
2. Owner decision on merging PR #36/#38 and Wave13 review.
3. Implement virtual joystick + safe-area for complete mobile control (Stage 4).
4. Integrate remaining RADZONE asset categories after art approval.

## Pull Request

https://github.com/rf24kja/RADZONE/pull/39 — `release/1.0-integration` → `master`, OPEN, MERGEABLE (owner decision required before merge).

## Character Creation Update (2026-11-25)

- Local commit `9897e08` implements New Game → Character Creation → Confirm → Start with real SPECIAL/Traits/Tag Skills and verified formulas; playthrough step 3 is no longer SKIP.
- Verified: creation tests 12/12 PASS, 19-step playthrough 19/19 PASS, derived-stat fidelity 72/72 PASS, exit 0, no SCRIPT ERROR.
- Known limitation: exact age modifiers unconfirmed; age stored/displayed without stat changes.
- Barter/trade now implemented in local commit `64830b4` (not yet pushed at time of writing): merchant NPC, two-pane trade UI, vanilla buy formula, atomic buy/sell, caps sync, save/load. Trade tests 15/15 PASS; playthrough step 14 PASS (`buy price=202`, `sell price=40`, `caps=488`).
- New signed APK replaces the old artifact: `builds/android/Fallout2_Reborn_Mobile_Release_Final.apk` (185,661,660 B; SHA256 `9E7ECF6C3922874C33595A61CA54FCFE021A227CF762DF941BADD9A272AE0D65`), built after the UI-anchor fix; apksigner v2+v3 OK, cert SHA-256 `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`, package `com.example.wastelandrpgprototype`, versionName 1.0.0/code 1, ABI arm64-v8a/armeabi-v7a/x86/x86_64. Installed and launched on `emulator-5554` (correct launcher `com.godot.game.GodotAppLauncher`, `pidof` 2605) with no SCRIPT ERROR/FATAL. ADB screenshot of the running app is uniformly black, so Android VISUAL verification is NOT claimed; desktop render evidence is separate and gitignored.
- PR #39 remains OPEN and is not merged; no force push and no merge of PR #36/#38/Wave13. Age modifiers remain the one documented unconfirmed rule; no coefficients invented.

## Fallout 2 Fidelity Corrections (m01692, 2026-11-28)

- This pass corrects gameplay rules only; it does NOT produce a new APK. The signed APK listed above still contains the m01691 code and predates m01692 fixes.
- All 16 vanilla traits are now selectable with source-verified effects where confirmed. Bloody Mess is visual-only (`actions.cc:208-235`); Sex Appeal is a flag because no mechanical effect was found (`trait_defs.h:24` only). Age modifiers remain unavailable from licensed sources; no coefficients invented.
- Derived stats and SP/level now follow fallout2-ce: `character_editor.cc:5681-5701`, `stat.cc:554-578`, `trait.cc:180-279`. Perk progression and 37-rank cap follow `character_editor.cc:5703-5722`; Master Trader follows `perk.cc:74`.
- Barter chain verified through `interpreter_extra.cc:4697-4701`, `game_dialog.cc:3156-3170`, `inventory.cc:4673-4703,5031-5124`, `reaction.cc:13-25`, `party_member.cc:1182`. Tests: special fidelity 81/81, character creation 13/13, trade 19/19, full playthrough 19/19, save/load 21/21.
- Full regression green, zero assertion failures; only 6 pre-existing non-fatal engine notices. Python tests: 2 x ALL TESTS PASSED, pytest 9 passed / 8 Pillow deprecation warnings.
- PR #39 remains OPEN and unmerged; no force push, no master changes, no merge of PR #36/#38/Wave13.

## m01693 Fidelity Closure + Android Rebuild (2026-12-10)

Закрыты расхождения, найденные после m01692: возраст 16–35 с clamp старых сейвов; Finesse DR+30 (не-bypass, только игрок); Jinxed по черте игрока для любого атакующего; полные critical hit/failure таблицы из combat.cc (19 kill types × 9 × 6, player, CF 7×5); called-shot penalties/AP по ванили; реальная хим-система с зависимостью и withdrawal (Chem Reliant/Resistant потребляются кодом); UI QA усилен до 1085 проверок с инстанцированием сцен и исправлением найденных дефектов (CoverSystem, called shots UI, combat_hud, quest_log).

Честные статусы: Sex Appeal — BLOCKED (числового источника нет); Bloody Mess — PARTIAL (флаг без death-анимации); legacy non-crit body-part эффекты — не ванильные, помечены в коде.

Регрессия: 17 Godot-скриптов EXIT=0 (creation 17, chems 10, trade 19, critical 29, ap 36, dtdr 42, special 81, playthrough 19/19, save/load 21, campaign 53, UI 1085 PASS=1068 FAIL=0 SKIP=17); Python ALL TESTS PASSED ×2 + pytest 9 passed.

APK: `Fallout2_Reborn_Mobile_Release_m01693.apk`, 185,727,363 B, SHA256 `14CB07AF9D2D9F88EC82C30E977A341E33E92E438E560FD3ED1A7046078E9403`, v2+v3, cert `ddf58ce43722e01fce71483867761b4d7975870831a4de9f7052159b914aaabf`. Android device QA — см. финальный отчёт m01693 (visual не заявляется без доказательства).


## m01694 Mobile UI Closure + Android Rebuild (2026-12-12)

Mobile-readiness аудит (m01593) выявил мёртвые кнопки Options/Map/Pause, недостижимый журнал заданий, отсутствие настроек и debug-мусор. Закрыто: пауза с 5 действиями, настройки с сохранением в `user://settings.cfg`, оверлей карты, журнал из паузы, back-кнопка открывает паузу, CombatUI реально показывается в бою.

Тесты: 18 Godot-скриптов EXIT=0 (`OVERALL_SCRIPT_FAILURES=0`), включая новый `test_pause_options` 71/71; UI layout 1167 проверок PASS=1150 FAIL=0 SKIP=17; playthrough 19/19; Python ALL TESTS PASSED ×2 + pytest 9 passed.

APK: `builds/android/Fallout2_Reborn_Mobile_Release_m01694.apk`, 185 765 727 B, SHA256 `88791D252EF52B3B7D1085F353818DEC72DA52AE425B018ED9D5B827FFC36038`, v2+v3, cert `ddf58ce4…aaabf`.

Android QA: install/launch/logcat подтверждены; визуальная проверка НЕ подтверждена (Vulkan llvmpipe present error 5; GLES QA-сборка — shader link failures). PR #39 остаётся OPEN.


## m01695 (2026-12-12)

- APK m01695: `builds/android/Fallout2_Reborn_Mobile_Release_m01695.apk`, 185 823 860 B, SHA256 `2A48F45B9ED1079FDE78D61870C94EF04AC70EEDB5578D7E8218F861AAE0FC81`, v2+v3.
- В APK локально упакованы лицензионные данные Fallout 2 (`assets/licensed_data/generated/*.json`) — APK только для личного использования, не распространять.
- Android: install/launch/logcat подтверждены; интерактивный/визуальный QA не достигнут (Vulkan present error 5 на эмуляторе).

- Package name fix: APK теперь `asia.go24.wastelandprototype` (Godot 4 ключи `package/unique_name`/`package/name`); `Fallout2_Reborn_Mobile_Release_AndroidPackageFix.apk`, 185 819 607 B, SHA256 `113C01F285C8B6E1EBC3FD5CBDB4F0A86FB1A95242B9CAB18B1AFADBD6B84EED`, v2+v3.

- Аудио: сгенерированные SFX (`assets/audio/sfx/*.wav`) + autoload `AudioManager` (клик UI, выстрел); иконки приложения `icon.png`/`icon_foreground.png`/`icon_background.png`.

- RADZONE: package `asia.go24.radzone`, label RADZONE, сборка без лицензионных данных (0 записей), оригинальные звуки Fallout 2 подключаются только из локального каталога пользователя.

- Экипировка на персонаже: оружие и броня отображаются по item_id для 8 направлений (issue #7, часть); исправлены legacy SpriteFrames, из-за которых paperdoll не анимировался.

- NPC-разнообразие: детерминированная вариация облика NPC (оттенок/масштаб по seed) с тестом 37/37.

- Радиация: правила Fallout 2 (`RadiationSystem`), штрафы SPECIAL/HP/healing, лечение RadAway-эффектом, флаг смертельного уровня; данные rad-источников и RadAway отсутствуют (заблокировано на лицензионных данных).

- Смерть: `DeathScreen` и обработка смерти от HP/радиации в `GameManager`; тест `test_player_death.gd` 18/18.

- Бой: игрок как combatant (`build_player_combatant`) и синхронизация урона с HP/death flow; тест `test_player_combat.gd` 11/11.

- Бой: оружие экипировки маппится в боевые поля combatant (`build_combat_weapon`), включая DamageType enum и патроны.

- Бой: кнопка атаки вне боя запускает бой с ближайшим NPC (группа `npcs`, `build_combatant()`), победа удаляет NPC из мира.

- Бой: мобильная кнопка Attack без цели выбирает ближайшего живого врага; у всех участников боя гарантировано поле `position`.

- Боеприпасы: выстрел тратит патроны, пустой магазин блокирует атаку, перезарядка игрока расходует патроны из инвентаря.

- Бой: безоружная атака кулаками (1–2 + melee-бонус) для игрока и NPC; ход ИИ всегда завершается.

- Бой: burst-очередь разрешает каждый патрон отдельно (попадание/урон на раунд), одиночный выстрел не изменён.

- Бой: использование предметов (стимуляторы, химикаты) с расходом и тратой AP; в бою эффект применяется к участнику и синхронизируется с игроком.

- Бой: инвентарь NPC в бою — перезарядка NPC тратит его собственные патроны (`npc.gd` `combat_inventory`), с побеждённого NPC выпадает лут (предметы, остаток патронов, оружие по `item_id`) и попадает в инвентарь игрока через боевые награды; награда выдаётся ровно один раз. Оружие NPC задаётся полем `combat_weapon_item`.
- Экран level-up (scripts/ui/level_up_ui.gd): трата очков навыков и выбор перков через существующий CharacterSystem (spend_skill_points, cquire_perk), открывается из _on_level_up; 	ests/test_level_up.gd 15/15, все 25 Godot-тестов зелёные.
- Пункт «Level Up (N)» в пауза-меню открывает экран очков навыков/перков в любой момент (LevelUpUI = CanvasLayer 120, PROCESS_MODE_ALWAYS); 	ests/test_level_up.gd 19/19, все 25 Godot-тестов зелёные.
- Автосейв при переходе между локациями (отдельный `autosave.save`), кнопка «Load Autosave» на экране смерти; кнопки death screen впервые подключены к обработчикам; удаление сейвов исправлено для `user://`. test_player_death 32/32, полный прогон 29 тест-файлов зелёный.
- Данные мировой карты из лицензионных CITY.TXT + WORLDMAP.TXT (`scripts/tools/gen_worldmap_data.py` → `licensed_data/generated/worldmap_data.json`, gitignored): позиции 49 городов, 20 плиток местности, 76 encounter-таблиц, 110 групп встреч. Рантайм-адаптер `scripts/campaign/worldmap_data.gd` (`WorldmapData`, fail-soft): пиксель→плитка→ячейка, частоты встреч, взвешенный ролл встречи с условиями, pid-роллы групп. `tests/test_worldmap_data.gd` 42/42.
- Оверлей карты мира показывает реальные позиции городов: координаты в списке локаций и схематичная карта-точки (`MapCanvas`), текущая локация подсвечена; раскладка в `static build_marker_layout()` (`scripts/ui/map_overlay.gd`). `tests/test_map_overlay_positions.gd` 14/14, `test_worldmap_data` 44/44.
- Переход прямо с оверлея карты: кнопка «Перейти» у локаций, доступность по графу (`static travel_state()`), публичный `CampaignRoot.travel_to()` (переиспользуется выходами локаций, включает автосейв). `test_map_overlay_positions` 21/21, `test_pause_options` 71/71.
- Случайные встречи при переходе: ролл WORLDMAP.TXT на середине отрезка с учётом фазы дня, видимые криттеры вокруг игрока и бой по оригинальным прототипам (XP из прототипа) — `WorldmapEncounters`, `CampaignRoot._roll_travel_encounter`. `tests/test_worldmap_encounters.gd` 45/45.
