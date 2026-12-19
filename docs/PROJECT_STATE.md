# PROJECT_STATE (зеркало)

> Канон: `C:\Code\REA_FALLOUT\PROJECT_STATE.md`. Синхронизировано 2026-12-19; правки вносить в корневой канон.

# RADZONE — Project State (единственный источник истины)

*Обновлено: 2026-12-19. Архив старого лога (до 2026-12-16): `Fallout2_Reborn_Mobile/docs/archive/PROJECT_STATE_LOG_up_to_2026-12-16.md`.*

## Цель

Публикуемая мобильная post-apocalyptic RPG с **оригинальным IP**: механики, глубина и дисциплина баланса — по планке Fallout 2; мир, имена, арт, тексты и звук — только собственные.

**Решения владельца:**
- Публикация: Google Play, package id `asia.go24.radzone`, label `RADZONE` (m00127).
- Лицензия: проприетарная EULA, All Rights Reserved (`LICENSE`, `NOTICE`).
- Порядок: Фаза C (гигиена/безопасность) → Фаза A (оригинальный IP + полная игра) (m00065).
- Скоуп 1.0 ×10–20: 10–15 хабов, 60–80 карт, 80–120 квестов, 200–300 диалогов, 150–250 криттеров, 40–60 ч игры (m00075).
- Физического ARM64-устройства нет; QA на сервере позже (m00075). C2 (переписывание истории + force-push) — одобрено (m00556).
- Арт-директива владельца (2026-11-10): только встроенная генерация изображений ChatGPT; Runway запрещён.

План: `Fallout2_Reborn_Mobile/docs/superpowers/plans/2026-12-17-radzone-1.0.md`
Аудит: `Fallout2_Reborn_Mobile/docs/AUDIT_2026-12-17.md`
IP-реестр: `Fallout2_Reborn_Mobile/docs/IP_REGISTRY.md`
Инцидент ключей: `Fallout2_Reborn_Mobile/docs/SECURITY_INCIDENT_2026-12-18.md`

## Фактическое состояние (проверено 2026-12-19)

| Метрика | Значение |
|---|---|
| Движок | Godot 4.7.2.stable (gl_compatibility), Android SDK 36 / minSdk 21, JDK 21 |
| Git | ветка `release/1.0-integration`; HEAD `5337439` (запушен); 911 tracked; `.git` 98 МБ (после `git filter-repo` 2 прохода); remote `https://github.com/rf24kja/RADZONE.git` (публичный) |
| A1 | изменения IP-очистки — в коммите от 2026-12-19 (см. `git log -1`), запушены вместе с доками |
| Тесты | **43 файла, FAILED: 0** (`scripts/tools/run_all_tests.ps1`, ~150 с); `tests/test_save_system.gd` 28 проверок; `tests/test_ip_hygiene.gd` 202 файла / 6 проверок PASS |
| QA APK | `builds/android/RADZONE_QA_v1.0.0.apk`, 103.12 МБ, SHA256 `86119E44…BBC439`, подписан `CN=Android Debug` (`keystore/debug.keystore`), arm64-v8a + x86_64 (собран до A1 — пересобрать) |
| Release APK | `builds/android/RADZONE_Release_v1.0.0.apk`, 74.03 МБ, SHA256 `3787F0A5…B9F8`, `CN=RADZONE` (RSA 4096, SHA256 `3877d162…422c`), v2+v3, только arm64-v8a (собран до A1 — пересобрать) |
| Release-ключ | `C:\Users\rf24k\.radzone\keystore\radzone-release.jks` (PKCS12, alias `radzone`, действ. до 2054-05-05); пароль только в `~/.radzone/keystore/CREDENTIALS.txt`; копия `keystore/radzone-release.jks` (gitignored) |
| Бэкап до перезаписи | `C:\Code\REA_FALLOUT\radzone-backup-2026-12-18.bundle` (164 МБ, локально) |
| Сборка | `build_android.ps1` (PowerShell 5.1). Release: env `GODOT_ANDROID_KEYSTORE_RELEASE_USER=radzone`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=<из CREDENTIALS.txt>`. Ключи пресета Godot 4.7.2 — без префикса `android/`: `keystore/release*` |

## Фаза C — выполнена (2026-12-18)

| ID | Статус | Факт |
|---|---|---|
| C1 | ✅ | новый Release-ключ, env-подпись, `keystore/*` в пресетах, старые ключи удалены из индекса |
| C2 | ✅ | `git filter-repo` удалил из истории `stage_f0_decoded`, `renders`, `build*`, `artifacts`, `keystore`, `release*.jks`, `custom_template_fixed_decoded` и секреты; `.git` 1.2 ГБ → 98 МБ; tracked 7761 → 909; `origin/release/1.0-integration` переписан и запушен |
| C3 | ✅ | `exclude_filter`: tests/docs/renders/stage_f0_decoded/github-assets/art_preview; `art/**` оставлен (7 рантайм-иконок `icon_path` в `res://art/production/painterly_v3|v4`) |
| C4 | ✅/🟡 | единый контракт: Debug/QA/Release → APK; `.aab` отложен (нужен Android Gradle build template) |
| C5 | 🟡 | `.github/workflows/ci.yml` — черновик: только job тестов; smoke/Python-джобы и фикстуры не добавлены |
| C6 | ✅ | `LICENSE`, `NOTICE`, `docs/BRANDING_AND_IP.md`, `AGENTS.md`, канон `PROJECT_STATE.md`, `TEST_RESULTS.md`, `NEXT_ACTIONS.md` |
| C7 | ✅ | interact E/F (69/70); debug-дерево сцен под `radzone/debug_scene_tree`; SaveSystem: конверт `{version, checksum, payload}`, атомарная запись, `quicksave.save` отдельно; `Inventory.get_max_weight()` от `derived.carry_weight`; `GameLog`; тест 28 проверок |

## Фаза A — прогресс

| ID | Статус | Факт |
|---|---|---|
| A1 | ✅ | `docs/IP_REGISTRY.md`; переименованы `data/*.json` (валюта `scrip`, stimshot, rad_flush, rad_shield, Bastion Mk I/II, Iron Order, Directive, оригинальные хемы, существа `MUTANT_BRUTE`/`ROTTER`/`PACK_OX`/`SCORPION`/`BLOATER`/`CHIMERA`/`APEX_PREDATOR`/`RAVAGER`, `purifier_core`); 16 трейтов и 14 перков — оригинальные названия/описания; фракции/репутации `bunker9`/`iron_order`/`ashfall`/`crossroads`/`north_road`; `audio_manager.gd` без Fallout-ветки; `campaign_loader.gd`/`campaign_root.gd`: видимая ошибка `DataUnavailableOverlay` и старт с первого доступного id; `tests/test_ip_hygiene.gd` |
| A2 | ⏳ | контент ×10–20 (10–15 хабов, 60–80 карт, 80–120 квестов, 200–300 диалогов, 150–250 криттеров) — следующая задача |
| A3–A7 | ⏳ | по плану |

### Остатки Фазы A (вне A1)

- `docs/BRANDING_AND_IP.md`: пункты 3–5 плана вывода — собственный арт вместо `art/**`, контент в `res://data/campaign/`, юридическая проверка перед стором.
- `licensed_data/**` и `stage_f0_decoded/**` не коммитятся и не входят в APK (в APK кампания пустая → показывается видимая ошибка; для полной игры нужен собственный контент A2).
- GitHub: старые объекты (ключи/большие файлы) доступны в dangling-объектах до GC; `master` и прочие ветки не переписаны.
- CI: CI-черновик покрывает только тесты; нужны smoke/Python и фикстура `tests/fixtures/campaign_min/`.
- APK в `builds/android/` собраны до A1 — пересобрать QA и Release после коммита A1.

## Готовность систем (оценка)

| Система | Готовность |
|---|---|
| SaveSystem | 90% |
| Inventory / Trade | 80% |
| Combat | 72% |
| Character / CharacterCreation | 85% |
| Quests / Dialogues | 50% |
| Campaign | 15% в APK (контент A2) |
| UI | 70% |
| Audio | 60% |
| Android build | 70% |
| IP-чистота | 65% (A1 done; арт/контент/юр. — впереди) |
| Docs | 65% |
| Git hygiene | 80% |
| **Релиз 1.0** | **~30%** (прототип; нужна Фаза A) |

## Команды

```powershell
# Тесты (43 файла)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/tools/run_all_tests.ps1

# IP-гигиена отдельно
& "C:\tools\Godot\4.7.2\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/test_ip_hygiene.gd --quit-after 400

# Сборка QA
powershell -NoProfile -ExecutionPolicy Bypass -File ./build_android.ps1 -BuildType QA

# Сборка Release (пароль из CREDENTIALS.txt)
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER="radzone"
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="<storepass>"
powershell -NoProfile -ExecutionPolicy Bypass -File ./build_android.ps1 -BuildType Release
```

## Журнал

- **2026-12-17** — аудит (`docs/AUDIT_2026-12-17.md`), план 1.0, решение: Фаза C → Фаза A, оригинальный IP.
- **2026-12-18** — Фаза C: ротация ключа, Godot keystore-keys fix, QA/Release APK, C7 (save/logger/carry weight), C2 (filter-repo + force-push), docs/LICENSE, CI-черновик; коммиты `0969ce5`, `09010d3`, `e0ddfb3`, `2dd812d`, `74f6016`, `453d2d0`; после перезаписи истории `98f6b5f`, `5337439`.
- **2026-12-19** — A1: IP_REGISTRY, очистка `data/*.json` и рантайм-скриптов, оригинальные трейты/перки/хемы/фракции/существа, аудио без Fallout-ветки, видимая ошибка кампании, `test_ip_hygiene.gd`; тесты 43/0; изменения закоммичены и запушены (см. `git log -1`).
