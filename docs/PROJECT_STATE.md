# PROJECT STATE — RADZONE

> Зеркало рабочего файла `C:\Code\REA_FALLOUT\PROJECT_STATE.md` (единственный источник истины).
> Обновлять оба одновременно. План: `docs/superpowers/plans/2026-12-17-radzone-1.0.md`, аудит: `docs/AUDIT_2026-12-17.md`.


*Обновлено: 2026-12-17. Предыдущая версия описывала состояние 2026-10-21 и устарела на ~2 месяца работы.*

## Цель

Публикуемая мобильная post-apocalyptic RPG с **оригинальным IP**: механики, глубина и дисциплина баланса — по планке Fallout 2; мир, имена, арт, звук, тексты, карты — только собственные.

**Решения (2026-12-17):**
- Публикация: Google Play, package id `asia.go24.radzone`, label `RADZONE`.
- Лицензия: проприетарная EULA, All Rights Reserved.
- Порядок работ: Фаза C (гигиена, неделя 1) → Фаза A (оригинальный IP + полная игра).
- Скоуп 1.0: полноценная RPG (10–15 хабов, 60–80 карт, 80–120 квестов, 200–300 диалогов, 40–60 ч).
- Устройство для QA: пока нет, планируется сервер/облако позже.

План: `docs/superpowers/plans/2026-12-17-radzone-1.0.md`
Аудит: `docs/AUDIT_2026-12-17.md`

## Фактическое состояние (по аудиту 2026-12-17)

| Метрика | Значение |
|---|---|
| Движок | Godot 4.7.2 (gl_compatibility) |
| Git | 196 коммитов, HEAD `b88d2e4` (2026-12-16), ветка `release/1.0-integration` |
| Скрипты | 118 `.gd` (64 non-test, 1077 функций, 97.6% типизированы) |
| Автолоады / сцены | 15 / 26 |
| Тесты | 41 файл, ~883 проверки, 0 падений (раннер `scripts/tools/run_all_tests.ps1`) |
| Release APK | `builds/android/RADZONE_Release_v1.0.0_signed.apk`, 178.8 МБ, 4 ABI |
| Готовность: прототип / демо / релиз | 70–75% / 30–35% / 25–30% |

## Блокеры P0

1. **Секреты в git** — 4 keystore отслеживаются, `export_presets.cfg:95-97` содержит пароль. Ключ скомпрометирован.
2. **Пустая кампания в APK** — `export_presets.cfg:81` исключает `licensed_data/**`; `campaign_loader.gd:53` → `available=false`; `campaign_root.gd:86-121` грузит пустую локацию.
3. **IP-риск** — Fallout-имена предметов/перков/трейтов/фракций, 1361 Fallout WAV + 11 JSON; `audio_manager.gd:23-24` предпочитает Fallout SFX; `docs/BRANDING_AND_IP.md` утверждает обратное.

## Готовность систем

| Система | Готовность | Главный пробел |
|---|---:|---|
| CombatSystem (1609 LOC) | 72% | упрощённый hit chance, burst как одиночный, AI без движения/укрытий |
| CharacterSystem / SPECIAL | 85% | 14 перков 1:1 Fallout 2 (IP) |
| CharacterCreation / трейты | 85% | 16 трейтов 1:1 Fallout 2 (IP) |
| Inventory / экипировка | 75% | хардкод 200 веса / 30 слотов, placeholder-иконки |
| Quests | 50% | 3 захардкоженных квеста; данные не в APK |
| Dialogues | 50% | 3 захардкоженных диалога; адаптер к 801 в `dialog_index.json` |
| SaveSystem | 85% | нет checksum/атомарности, `quick_save` ≡ слот 0 |
| Campaign / Worldmap / MAP-парсер | 65% dev / 15% APK | нет данных в APK; лифты не работают |
| UI / HUD / mobile controls | 70% | полный Android-прогон не выполнен |
| AudioManager | 60% | Fallout SFX в приоритете, нет музыки |
| Android build / release | 55% | раздутый APK, рассинхрон пресетов, ручная подпись |
| Документация / процесс | 40% | два PROJECT_STATE, нет LICENSE, битый AGENTS.md |
| Git-гигиена | 35% | 7770 tracked, `.git` 1.17 ГБ |
| IP / legal | 30% | Fallout-производные данные и звук |

## Команды

```powershell
# Тесты
cd C:\Code\REA_FALLOUT\Fallout2_Reborn_Mobile
powershell -ExecutionPolicy Bypass -File scripts\tools\run_all_tests.ps1

# Godot
C:\tools\Godot\4.7.2\godot\Godot_v4.7.2-stable_win64_console.exe

# Сборка Android
powershell -ExecutionPolicy Bypass -File .\build_android.ps1
```

## Текущий фокус

Фаза C — гигиена (неделя 1): C1 ротация ключей, C2 чистка истории git, C3 чистка APK, C4 единый контракт сборки, C5 CI, C6 документация/лицензия, C7 быстрые баги.

## Журнал

- 2026-12-17 — аудит (360 строк), тесты 41/41 PASS, план 1.0 утверждён, PROJECT_STATE переписан.
- 2026-10-21 — Stage C.5: Android APK, 28 тестов (устарело).
