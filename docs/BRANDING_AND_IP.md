# Branding and Intellectual Property — фактическое состояние

> Переписано 2026-12-17 по результатам аудита `docs/AUDIT_2026-12-17.md`.
> Предыдущая версия этого файла утверждала «No original assets (art, audio, text) are copied into this project» — **это неверно**, см. ниже.

## Статус проекта

RADZONE — самостоятельная коммерческая игра, планируемая к публикации в Google Play.
Проект **не связан** с Bethesda Softworks, Microsoft, Interplay или иными
правообладателями Fallout. Fallout 2 используется исключительно как
исследовательский референс при разработке механик.

## Идентичность

| Параметр | Значение |
|---|---|
| Package ID | `asia.go24.radzone` |
| App Label | `RADZONE` |
| Project Name | `RADZONE` |
| Лицензия | проприетарная, All Rights Reserved (`LICENSE`) |

## Что НЕ является нарушением

Идеи, правила и механики (система SPECIAL как числовая модель, формулы
вероятности попадания, экономика, структура квестов) не охраняются
авторским правом. Их самостоятельная реализация допустима.

## Что ЯВЛЯЕТСЯ нарушением (текущее состояние, требует замены)

| Категория | Факты | Файлы |
|---|---|---|
| Названия предметов | Stimpak, RadAway, Rad-X, T-45, T-51b, Brotherhood/Enclave Armor | `data/weapons.json`, `armor.json`, `healing.json`, `chems.json`, `utility.json` |
| Трейты (16) | 1:1 с Fallout 2, включая названия и эффекты | `scripts/ui/character_creation.gd` |
| Перки (14) | 1:1 с Fallout 2 | `scripts/systems/character_system.gd` |
| Фракции / репутация | `vault13`, `brotherhood`, `necropolis` | `scripts/systems/quest_manager.gd` |
| Звук | 1361 WAV из Fallout 2 | `assets/audio/**` |
| Игровые данные | 11 JSON: 492 предмета, 483 криттера, 171 карта, 801 диалог | `stage_f0_decoded/assets/data/**` |
| Арт | 71 PNG неясного происхождения, часть — рендеры оригинальных моделей | `art/**`, `renders/**` |
| Приоритет аудио | Fallout SFX предпочитается своим | `scripts/autoload/audio_manager.gd:23-24` |

Дополнительно: `export_presets.cfg:81` исключает `licensed_data/**` из сборки —
то есть в APK этих данных нет, но они лежат в git и в рабочем дереве.

## План вывода (Фаза A1 плана 1.0) — выполнено 2026-12-19

Канон замен и запрещённые токены: `docs/IP_REGISTRY.md`. Автогейт: `tests/test_ip_hygiene.gd`
(сканирует runtime-контент `scripts/`, `data/`, `scenes/`, `assets/` — текстовые `.gd/.json/.tscn/.tres`,
а также `project.godot` и `export_presets.cfg`; результат 2026-12-19: 202 файла, 0 нарушений).

1. [x] Реестр запрещённых токенов + автотест гигиены IP (`tests/test_ip_hygiene.gd`).
2. [x] Переписаны предметы, хемы, трейты, перки, фракции, локации, квесты и аудио-ветка (`audio_manager.gd`) — собственные названия и описания.
3. [ ] Заменить производный арт собственными ассетами (Blender → Godot) — `art/**` остаётся в APK (7 runtime `icon_path`).
4. [ ] Контент (карты, диалоги, криттеры) — только собственный, в `res://data/campaign/` (источник `res://licensed_data/generated/` в APK не входит).
5. [ ] Юридическая проверка перед публикацией в сторе.

## Миграция package id

Смена package id на `asia.go24.radzone` ломает совместимость с ранее
установленными сборками (`asia.go24.wastelandprototype`). Публичных
пользователей нет, миграция сейвов не требуется.
