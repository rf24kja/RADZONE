> Зеркало корневого `C:\Code\REA_FALLOUT\PROJECT_STATE.md` (канон). Этот файл — копия для репозитория (синхронизируется вручную).
> Не редактировать напрямую: правки в канон, затем копировать сюда.

# RADZONE — Project State (единственный источник истины)

*Обновлено: 2026-12-18. Архив старого лога состояния (до 2026-12-16): `Fallout2_Reborn_Mobile/docs/archive/PROJECT_STATE_LOG_up_to_2026-12-16.md`.*

## Цель

Публикуемая мобильная post-apocalyptic RPG с **оригинальным IP**: механики, глубина и дисциплина баланса — по планке Fallout 2; мир, имена, арт, тексты и звук — только собственные.

**Решения (2026-12-17):**
- Публикация: Google Play, package id `asia.go24.radzone`, label `RADZONE`.
- Лицензия: проприетарная EULA, All Rights Reserved (`LICENSE`, `NOTICE`).
- Порядок работ: Фаза C (гигиена, неделя 1) → Фаза A (оригинальный IP + полная игра).
- Скоуп 1.0: полноценная RPG — 10–15 хабов, 60–80 карт, 80–120 квестов, 200–300 диалогов, 150–250 NPC, 40–60 ч. игры.
- Устройство для QA: пока нет; планируется сервер/облако позже.

План: `Fallout2_Reborn_Mobile/docs/superpowers/plans/2026-12-17-radzone-1.0.md`
Аудит: `Fallout2_Reborn_Mobile/docs/AUDIT_2026-12-17.md`

## Фактическое состояние (проверено 2026-12-18)

| Метрика | Значение |
|---|---|
| Движок | Godot 4.7.2 (gl_compatibility), Android SDK 36 / minSdk 21, JDK 21 |
| Git | HEAD `e0ddfb3`, ветка `release/1.0-integration`; 199 коммитов; на GitHub не запушено |
| Скрипты | 118 `.gd` (64 non-test, 1077 функций, 97.6% типизированы) |
| Автолоады / сцены | 15 / 26 |
| Тесты | 42 файла, 0 падений (`scripts/tools/run_all_tests.ps1`); новый `tests/test_save_system.gd` — 28 проверок |
| QA APK | `builds/android/RADZONE_QA_v1.0.0.apk` — 103.12 МБ, SHA256 `86119E44…BBC439`, arm64-v8a + x86_64, v2+v3, подпись debug-ключом `keystore/debug.keystore` (CN=Android Debug) |
| Release APK | `builds/android/RADZONE_Release_v1.0.0.apk` — 74.03 МБ, SHA256 `3787F0A5…B9F8`, arm64-v8a, v2+v3, подпись ключом RADZONE `keystore/radzone-release.jks` (alias `radzone`, RSA 4096, CN=RADZONE, OU=Mobile, O=RADZONE, C=KZ) |
| Release-креды | `~/.radzone/keystore/CREDENTIALS.txt` (строка `storepass:`), в репо не хранятся; сборка через env `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` |

## Блокеры и риски

1. **Секреты в истории git — частично закрыто.** Ключ ротирован: старые `keystore/release.keystore`, `release.jks`, `release_jks.keystore`, `release_export.keystore` удалены из индекса и с диска (бэкап в `%TEMP%\opencode\old_keystores`), пароль `change_this_password` вычищен из `export_presets.cfg`. **Но старые ключи и пароль остаются в истории git** (`b88d2e4` и ранее) → задача C2 (переписать историю: `git filter-repo`, затем force-push — только с одобрения владельца; инструмент не установлен).
2. **Пустая кампания в APK — открыто.** `export_presets.cfg:81` исключает `licensed_data/**`; `campaign_loader.gd:53` → `available=false`; `campaign_root.gd:86-121` грузит пустую локацию. Нужны собственные данные кампании (Фаза A).
3. **IP / legal — в работе (только документация).** `LICENSE`, `NOTICE`, `docs/BRANDING_AND_IP.md` приведены к фактам; Fallout-производные данные и 1361 WAV ещё в репо (в APK не входят через exclude_filter), `audio_manager.gd:23-24` предпочитает Fallout SFX. Нужен `docs/IP_REGISTRY.md` и оригинальный контент (Фаза A).
4. **AAB.** Release собирается как APK; `.aab` требует установить Android build template (gradle) — отложено.

## Готовность систем

| Система | Готовность | Главный пробел |
|---|---:|---|
| CombatSystem (1609 LOC) | 72% | упрощённый hit chance, burst как одиночный, AI без движения/укрытий |
| CharacterSystem / SPECIAL | 85% | 14 перков 1:1 Fallout 2 (IP) |
| CharacterCreation / трейты | 85% | 16 трейтов 1:1 Fallout 2 (IP) |
| Inventory / экипировка | 78% | вес от `derived.carry_weight` (Might), слоты всё ещё 30; placeholder-иконки |
| Quests | 50% | 3 захардкоженных квеста; данные не в APK |
| Dialogues | 50% | 3 захардкоженных диалога; адаптер к 801 в `dialog_index.json` |
| SaveSystem | 90% | ✅ конверт с версией/checksum, атомарная запись, отдельный `quicksave.save`; тест 28 проверок |
| Campaign / Worldmap / MAP-парсер | 65% dev / 15% APK | нет данных в APK; лифты не работают |
| UI / HUD / mobile controls | 70% | полный Android-прогон не выполнен; interact = E/F (69/70) |
| AudioManager | 60% | Fallout SFX в приоритете, нет музыки |
| Android build / release | 65% | ключи пресетов исправлены (`keystore/*`), QA/Release подписаны, ручной скрипт; AAB нет |
| Документация / процесс | 55% | один канон состояния, LICENSE/NOTICE; нет CI, нет IP registry |
| Git-гигиена | 40% | 199 коммитов, `.git` ~1.17 ГБ, секреты в истории, 7770 tracked |
| IP / legal | 35% | Fallout-производные данные и звук в репо |

## Команды

```powershell
# Тесты (42 файла)
cd C:\Code\REA_FALLOUT\Fallout2_Reborn_Mobile
powershell -ExecutionPolicy Bypass -File scripts\tools\run_all_tests.ps1

# Godot
C:\tools\Godot\4.7.2\godot\Godot_v4.7.2-stable_win64_console.exe

# Сборка Android (QA APK | Release APK требует env-креды | Debug APK)
powershell -ExecutionPolicy Bypass -File .\build_android.ps1 -BuildType QA

# Release: пароль из ~/.radzone/keystore/CREDENTIALS.txt (строка storepass)
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = "radzone"
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = "<storepass>"
powershell -ExecutionPolicy Bypass -File .\build_android.ps1 -BuildType Release
```

## Реализовано в Фазе C

- **C1** ✅ Ротация ключей: новый release-ключ `keystore/radzone-release.jks`; пароль только в `~/.radzone/keystore/CREDENTIALS.txt`; старые keystore удалены из репо; `*.jks` в `.gitignore`; `keystore/debug.keystore` намеренно оставлен (публичный debug-ключ). Исправлен контракт ключей Godot 4.7.2: `android/keystore/*` игнорируются, рабочие ключи — `keystore/release`, `keystore/release_user`, `keystore/release_password`; `build_android.ps1` подставляет user/pass из env только в секцию пресета `Android Release` и восстанавливает файл после сборки.
- **C3** ✅ `exclude_filter` дополнен: `tests/**`, `docs/**`, `renders/**`, `stage_f0_decoded/**`, `github-assets/**`, `handoff_neighbor.md`, `scenes/art_preview/**`; `art/**` НЕ исключён (7 runtime PNG из `art/production/...` используются данными).
- **C4** ✅ Пресеты: `Android Debug` → `builds/android/RADZONE_Debug.apk`; `Android Release` → `RADZONE_Release_v1.0.0.apk` (только arm64-v8a); `RADZONE QA APK` → `RADZONE_QA_v1.0.0.apk` (arm64-v8a + x86_64). Badging проверен (package `asia.go24.radzone`, label `RADZONE`, versionName 1.0.0).
- **C6** ✅/🟡 Один канон `PROJECT_STATE.md` + зеркало `docs/PROJECT_STATE.md`; старый 870-строчный лог → `docs/archive/`; `AGENTS.md` починен (блок Build & Test); `LICENSE`, `NOTICE`; `docs/BRANDING_AND_IP.md` переписан по фактам. Осталось: `docs/IP_REGISTRY.md` (в Фазе A).
- **C7** ✅ `interact` = E/F (69/70) в `project.godot:59-65`; `_is_ui_focused` проверен — ок; `_debug_scene_tree` закрыт `OS.is_debug_build()` + `radzone/debug_scene_tree` (`game_manager.gd:474`); `SaveSystem` — версионированный конверт + SHA-256 checksum + атомарная запись + отдельный `quicksave.save` + отказ на будущую версию/битый файл; `Inventory.get_max_weight()` из `derived.carry_weight`; добавлен `GameLog` (`scripts/core/logger.gd`, `radzone/log_level`).
- **C2** ❌ Чистка истории git (ожидает решения владельца по force-push).
- **C5** ❌ CI (GitHub Actions) не настроен.

## Журнал

- 2026-12-18 — Фаза C (C1/C3/C4/C6/C7): ротация ключа, env-подпись Release, исправление ключей пресетов, QA APK 103.12 МБ и Release APK 74.03 МБ проверены `apksigner`; тесты 42/42; коммиты `0969ce5`, `09010d3`, `e0ddfb3`.
- 2026-12-17 — аудит (`docs/AUDIT_2026-12-17.md`), план 1.0 (`docs/superpowers/plans/2026-12-17-radzone-1.0.md`), 41/41 тестов PASS, PROJECT_STATE переписан.
- 2026-10-21 — Stage C.5 (архив, устарело).
- 2026-12-18 12:12: C2 выполнен — `git filter-repo` (2 прохода: 1-й — stage_f0_decoded/renders/build/builds/artifacts/keystore/release*.jks + redact-текст; 2-й — custom_template_fixed_decoded), `.git` 1.2G → 98 МБ, tracked 7761 → 909; `keystore/debug.keystore` возвращён (SHA-256 32:08:AD:...), `REMOTE release/1.0-integration` force-pushed `b88d2e4` → `98f6b5f`; тесты 42/0. Бэкап до перезаписи: `C:\Code\REA_FALLOUT
adzone-backup-2026-12-18.bundle` (164 МБ). Остаётся: GitHub GC старых объектов; другие remote-ветки не переписывались.
