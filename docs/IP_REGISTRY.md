# IP Registry — канон RADZONE (Фаза A1)

> Создан 2026-12-19 по плану `docs/superpowers/plans/2026-12-17-radzone-1.0.md`, задача A1.
> Источник истины для замен Fallout-токенов в коде, данных и сценах.
> Автопроверка: `tests/test_ip_hygiene.gd` (сканирует `res://scripts`, `res://data`, `res://scenes`, `res://assets` — текстовые `.gd/.json/.tscn/.tres` — а также `project.godot` и `export_presets.cfg`).

## Правила

1. **RADZONE — оригинальный IP** (решение владельца, 2026-12-17). Названия предметов, существ, фракций, локаций, трейтов, перков, хемов, тексты диалогов и квестов — только собственные.
2. Fallout 2 — исследовательский референс **механик** (SPECIAL, формулы, структура). Чужие имена, тексты, аудио, изображения и данные запрещены.
3. `licensed_data/**`, `stage_f0_decoded/**`, `.local/**` не коммитятся и не попадают в APK/бандл.
4. Новые сущности добавляются в этот реестр до коммита; если имя содержит запрещённый токен — тест `test_ip_hygiene.gd` падает.

## Запрещённые токены (regex теста, case-insensitive)

```
\bcaps\b | stimpak | rad[-_ ]?away | rad[-_ ]?x\b | brotherhood | enclave | vault |
necropolis | arroyo | far[ _-]?go\b | \bhub\b | super[ _-]?mutant | \bghouls?\b |
brahmin | radscorpion | \bfloaters?\b | \bcentaurs?\b | wanamingo | death[ _-]?claw |
fallout | t-45 | t-51 | pip[-_ ]?boy | nuka | bottle[ _-]?caps? | microfusion |
fusion[ _-]?(core|cell) | water[ _-]?chip | \bgeck\b | wasteland | shady[ _-]?sands |
\bncr\b | new[ _-]?reno | new[ _-]?california | vault[ _-]?city | \bmentats?\b |
\bpsycho\b | buffout | daytripper | day[ _-]?tripper | \bjet\b | stimmt |
колпач | убежищ | некропол | арройо | фар[ _-]?го | \bхаб\b | пустош | чип | \bгул[а-яё]*
```

Исключения (не нарушение): слово `gecko` (настоящий вид ящерицы, ключи `GECKO`/`gecko` в `data/critical_hits.json`); `protected`/прочие английские слова, содержащие подстроку (`caps` в `capsule` не матчится из-за `\b`).

## Валюта

| Было | Канон |
|---|---|
| caps (колпачки) | **scrip** (скрип), «скрипт» в русских текстах |

Идентификаторы: `caps` → `scrip`; `GIVE_CAPS` → `GIVE_SCRIP`; `caps_amount` → `scrip_amount`; `not_enough_caps` → `not_enough_scrip`; `MerchantCapsLabel` → `MerchantScripLabel`; `PlayerCapsLabel` → `PlayerScripLabel`; `CapsLabel` → `ScripLabel`.

## Предметы (data/healing.json, data/ammo.json, item_database.gd)

| Было | Канон |
|---|---|
| Stimpak | **Stimshot** (`stimshot`) |
| Super Stimpak | **Super Stimshot** (`super_stimshot`) |
| RadAway | **RadFlush** (`rad_flush`) |
| Rad-X | **RadShield** (`rad_shield`) |
| Microfusion Cell | **Ion Cell** (`ion_cell`, ammo_class `ION_CELL`) |
| Microfusion Overcharge | **Ion Overcharge** (`ion_overcharge`) |
| Water Chip | **Purifier Core** (`bunker9_purifier_core`) — «модуль очистителя» |
| Fusion core / fusion cell | **Reactor core** / **power cell** (`reactor_core_required`) |

## Хемы (data/chems.json)

| Было | Канон | id |
|---|---|---|
| Mentats | **Cortex** | `cortex` |
| Psycho | **Rage** | `rage` |
| Buffout | **Bulk** | `bulk` |
| Jet | **Rush** | `rush` |
| Day Tripper | **Daydream** | `daydream` |
| Candy | **Candy** | `candy` |

## Силовая броня (data/armor.json, анимации/атласы)

| Было | Канон |
|---|---|
| T-45 | **Bastion Mk I** |
| T-51b | **Bastion Mk II** |
| Brotherhood Power Armor (`brotherhood_armor`) | **Iron Order Power Armor** (`iron_order_armor`) |
| Enclave Power Armor (`enclave_armor`) | **Directive Power Armor** (`directive_armor`) |
| `enclave_power_armor` (ассеты/анимации) | `directive_power_armor` |
| `vault_suit` / `armor_vault_suit` | `bunker_jumpsuit` / `armor_bunker_suit` |

## Существа (data/critical_hits.json, kill-type map)

| Было | Канон |
|---|---|
| super_mutant / SUPER_MUTANT | **mutant_brute / MUTANT_BRUTE** |
| ghoul / GHOUL | **rotter / ROTTER** |
| brahmin / BRAHMIN | **pack_ox / PACK_OX** |
| radscorpion / RADSCORPION | **scorpion / SCORPION** |
| floater / FLOATER | **bloater / BLOATER** |
| centaur / CENTAUR | **chimera / CHIMERA** |
| wanamingo / WANAMINGO | **apex_predator / APEX_PREDATOR** (kill-type → `BIG_BAD_BOSS`) |
| deathclaw / DEATH_CLAW | **ravager / RAVAGER** |
| gecko | gecko (не меняется — реальное животное) |

## Фракции, локации, квесты

| Было | Канон |
|---|---|
| `vault13` / Vault 13 / Убежище 13 | **`bunker9` / Bunker 9 / Бункер 9** |
| `brotherhood` | **`iron_order`** (Iron Order) |
| `enclave` | **`directive`** (Directive) |
| `hub` | **`crossroads`** (Crossroads / Перекрёсток) |
| `necropolis` | **`ashfall`** (Ashfall / Эшфолл) |
| `far_go` / Far Go | **`north_road` / North Road** (Северный Путь) |
| `arroyo` | удалён из fallback; старт — первая доступная локация (`campaign_root.gd`) |
| Vault Dweller | **Drifter** |
| `qst_find_vault` | `qst_find_bunker` |
| `obj_enter_vault` | `obj_enter_bunker` |
| `obj_raid_necropolis` / `choice_raid_necropolis` | `obj_raid_ashfall` / `choice_raid_ashfall` |
| `obj_repair_purifier` / `obj_install_chip` | `obj_repair_purifier` / `obj_install_core` |
| `water_chip` (target) | `bunker9_purifier_core` |
| `user://fallout2_data/` | `user://radzone_data/` |
| `tools/fallout2_import` | `tools/radzone_import` |
| `"source": "fallout2_import"` | `"source": "radzone_import"` |
| `FALLOUT_RED` / `FALLOUT_AMBER` | `RADZONE_RED` / `RADZONE_AMBER` |

## Трейты (scripts/systems/character_creation.gd, TRAIT_DEFS)

Канонические названия (id и эффекты сохранены):
**Prodigy, Battering Ram, Slight Build, Reckless, Brutal Swing, Quick Draw, Rapid Recovery, Precision, Civic Minded, Field Trained, Single Grip, Hexed, Chem Dependent, Iron Liver, Gore Hound, Rapport.**

## Перки (scripts/systems/character_system.gd, PERK_DEFS)

Канонические названия (id и эффекты сохранены):
**Keen Eye, Melee Flurry, Steady Aim, Thick Hide, Field Experience, Overdrive, Hardy, Well Read, Deadly Precision, Lethal Strikes, Marksman, Executioner, Master Negotiator.**

## Аудио (scripts/core/audio_manager.gd)

Fallout-ветка удалена: `ORIGINAL_NAMES`, `ORIGINAL_SFX_DIRS`, `has_original`, `_load_original`, `_load_wav_file` и пути `licensed_data/generated/sound/SFX`, `user://fallout2_data/sound/SFX` больше не используются. Звуки — только `res://assets/audio/sfx/*.wav`.

## Видимая ошибка без данных кампании

`campaign_root.gd` показывает экранное сообщение (`_show_data_unavailable_error()`) при `available == false` и не проваливается в пустую локацию; fallback старта — первая доступная локация (`str(ids[0])`).

## Арт

`art/**` остаётся в APK: 7 runtime `icon_path` в `data/*.json` ссылаются на `res://art/production/painterly_v3/items/*.png` и `res://art/production/painterly_v4/wave01/objects/weapons/pump_shotgun.png`. Перед публикацией — заменить на оригинальные ассеты (Фаза A, отдельная задача).
