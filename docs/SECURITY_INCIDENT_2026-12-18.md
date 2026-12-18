# Security incident — keystores in git history (2026-12-18)

## What happened

- Репозиторий `https://github.com/rf24kja/RADZONE.git` публичный (HTTP 200).
- В истории коммитов (ветка `release/1.0-integration`, до `b88d2e4`) отслеживались 4 keystore-файла: `keystore/debug.keystore`, `keystore/release.jks`, `keystore/release.keystore`, `keystore/release_jks.keystore`, а также `keystore/release_export.keystore` в рабочем дереве.
- `export_presets.cfg` в истории содержал `release_user="fallout2reborn"` и `release_password="change_this_password"`.

## Remediation (done 2026-12-18)

- Новый release-ключ: `~/.radzone/keystore/radzone-release.jks` (RSA 4096, alias `radzone`, validity 10000); копия `keystore/radzone-release.jks` (gitignored); пароль только в `~/.radzone/keystore/CREDENTIALS.txt` и env `GODOT_ANDROID_KEYSTORE_RELEASE_USER` / `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`.
- `export_presets.cfg` использует непрефиксованные ключи Godot 4.7.2 (`keystore/release`, `keystore/release_user`, `keystore/release_password`), пароль пустой (подаётся скриптом `build_android.ps1` из env).
- `.gitignore`: `*.jks`, `*.keystore` (кроме `!keystore/debug.keystore`), `/keystore/radzone-release.jks`, `/build/`, `/builds/`, `/renders/`, `/artifacts/`, `/stage_f0_decoded/`, `/custom_template_fixed_decoded/`, `/.local/`.
- История переписана `git filter-repo`: удалены пути `stage_f0_decoded`, `renders`, `build`, `builds`, `artifacts`, `keystore`, `custom_template_fixed_decoded`; `--replace-text`: `change_this_password`, `fallout2reborn` → `***REMOVED***`. Бэкап до перезаписи: `C:\Code\REA_FALLOUTadzone-backup-2026-12-18.bundle` (164 МБ, хранить локально, вне GitHub).
- `keystore/debug.keystore` (публичный Android debug-ключ, SHA-256 `32:08:AD:89:...:FA:1A`) возвращён в репозиторий отдельным коммитом.

## Residual risk / to do

- Старые объекты могут оставаться на GitHub как dangling до `git gc` на стороне GitHub — запросить поддержку GitHub об очистке, если требуется.
- Другие ветки на remote (`art/*` и т.д.) не переписывались; при необходимости — повторить force-push по ним.
- Все старые ключи считать скомпрометированными безвозвратно.
