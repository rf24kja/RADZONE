# Export and sign the Android Release APK.
#
# Godot keeps signing secrets (keystore path/user/password) in
# .godot/export_credentials.cfg, NOT in export_presets.cfg - a plain
# `godot --export-release` therefore fails with
#   "Code Signing: Could not find release keystore, unable to export."
# The exporter checks the GODOT_ANDROID_KEYSTORE_RELEASE_* environment
# variables first, so this script feeds them from export_presets.cfg
# (single source of truth) and then runs the export.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts/tools/export_android_release.ps1
#   ... -Godot "C:\tools\Godot\4.7.2\godot\Godot_v4.7.2-stable_win64_console.exe"
param(
    [string]$Godot = "godot",
    [string]$OutFile = "builds/android/RADZONE_Release_v1.0.0_signed.apk"
)

$ErrorActionPreference = "Stop"
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$presetsPath = Join-Path $projectRoot "export_presets.cfg"
$presets = Get-Content -Path $presetsPath -Raw

function Get-PresetValue([string]$Key) {
    # Several presets repeat the same keys (Debug presets often leave the
    # release keystore empty), so take the first non-empty value.
    $pattern = [regex]::Escape($Key) + '="([^"]*)"'
    foreach ($match in [regex]::Matches($presets, $pattern)) {
        if ($match.Groups[1].Value -ne "") {
            return $match.Groups[1].Value
        }
    }
    throw "Setting '$Key' not found (or empty) in export_presets.cfg"
}

$keystore = Get-PresetValue "android/keystore/release"
if ($keystore.StartsWith("res://")) {
    $keystore = Join-Path $projectRoot $keystore.Substring(6)
}
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $keystore
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = Get-PresetValue "android/keystore/release_user"
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = Get-PresetValue "android/keystore/release_password"

$outPath = Join-Path $projectRoot $OutFile
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $outPath) | Out-Null
& $Godot --headless --path $projectRoot --export-release "Android Release" $outPath
# Godot can return a nonzero code while still writing a valid APK (export
# warnings), so judge by the artifact instead of the exit code alone.
$apk = Get-Item $outPath -ErrorAction SilentlyContinue
if ($null -eq $apk -or $apk.Length -le 0) {
    throw "Android Release export failed (no APK at $outPath, Godot exit code $LASTEXITCODE)"
}
$apk | Select-Object FullName, Length
Get-FileHash $outPath -Algorithm SHA256 | Select-Object Algorithm, Hash
# Clear Godot's exit code so an embedding wrapper does not inherit it.
$global:LASTEXITCODE = 0
exit 0
