#Requires -Version 5.1
<#
.SYNOPSIS
    RADZONE Android build script (Debug / QA / Release).

.DESCRIPTION
    Exports the project with the matching preset in export_presets.cfg,
    verifies the package signature and prints package metadata.

    Release signing credentials are NEVER stored in the repository.
    Provide them via environment variables:
        $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER     = "<keystore alias>"
        $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = "<keystore password>"
    The script injects them into a temporary copy of export_presets.cfg,
    runs the export and restores the original file afterwards.

.PARAMETER BuildType
    Debug - dev APK (arm64-v8a + x86_64), debug keystore.
    QA    - QA APK (arm64-v8a + x86_64), debug keystore, release-like export.
    Release - store APK (arm64-v8a only), release keystore from env vars.

.EXAMPLE
    ./build_android.ps1 -BuildType QA

.EXAMPLE
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = "radzone"
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = "***"
    ./build_android.ps1 -BuildType Release
#>
param(
    [string]$GodotPath = "C:\tools\Godot\4.7.2\godot\Godot_v4.7.2-stable_win64_console.exe",
    [string]$ProjectPath = "C:\Code\REA_FALLOUT\Fallout2_Reborn_Mobile",
    [ValidateSet("Debug", "QA", "Release")]
    [string]$BuildType = "QA",
    [string]$OutputPath = "",
    [switch]$SkipDeviceCheck
)

$ErrorActionPreference = "Stop"

$presets = @{
    Debug   = @{ Preset = "Android Debug"; Flag = "--export-debug"; Out = "builds\android\RADZONE_Debug.apk" }
    QA      = @{ Preset = "RADZONE QA APK"; Flag = "--export-debug"; Out = "builds\android\RADZONE_QA_v1.0.0.apk" }
    Release = @{ Preset = "Android Release"; Flag = "--export-release"; Out = "builds\android\RADZONE_Release_v1.0.0.apk" }
}

$cfg = $presets[$BuildType]
$ExportPreset = $cfg.Preset
$ExportFlag = $cfg.Flag
if (-not $OutputPath) { $OutputPath = Join-Path $ProjectPath $cfg.Out }

$env:ANDROID_HOME = "C:\Android\Sdk"
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-21.0.12.101-hotspot"
$env:PATH += ";$env:ANDROID_HOME\platform-tools;$env:ANDROID_HOME\build-tools\36.0.0"
$env:ANDROID_NDK_HOME = "$env:ANDROID_HOME\ndk\25.1.8937393"

$BuildTools = "$env:ANDROID_HOME\build-tools\36.0.0"
$ApkSigner = "$BuildTools\apksigner.bat"
$Aapt2 = "$BuildTools\aapt2.exe"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host " RADZONE Android build: $BuildType" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

# --- preflight -------------------------------------------------------------
Write-Host ""
Write-Host "Checking prerequisites..." -ForegroundColor Yellow

if (-not (Test-Path $GodotPath)) {
    Write-Error "Godot not found at $GodotPath (pass -GodotPath)"
    exit 1
}
Write-Host "  [OK] Godot: $GodotPath" -ForegroundColor Green

if (-not (Test-Path "$ProjectPath\project.godot")) {
    Write-Error "Not a Godot project: $ProjectPath"
    exit 1
}
Write-Host "  [OK] Project: $ProjectPath" -ForegroundColor Green

$presetsFile = "$ProjectPath\export_presets.cfg"
if (-not (Test-Path $presetsFile)) {
    Write-Error "export_presets.cfg not found"
    exit 1
}
if (-not (Select-String -Path $presetsFile -Pattern ([regex]::Escape("name=`"$ExportPreset`"")) -Quiet)) {
    Write-Error "Export preset '$ExportPreset' not found in export_presets.cfg"
    exit 1
}
Write-Host "  [OK] Export preset: $ExportPreset" -ForegroundColor Green

if (-not (Test-Path "$env:ANDROID_HOME\platform-tools\adb.exe")) {
    Write-Error "Android SDK not configured at $env:ANDROID_HOME"
    exit 1
}
Write-Host "  [OK] Android SDK: $env:ANDROID_HOME" -ForegroundColor Green

$templateDir = "$env:APPDATA\Godot\export_templates\4.7.2.stable"
if (-not (Test-Path "$templateDir\android_debug.apk")) {
    Write-Error "Android export templates not found at $templateDir"
    exit 1
}
Write-Host "  [OK] Export templates: 4.7.2.stable" -ForegroundColor Green

$restorePresets = $false
if ($BuildType -eq "Release") {
    $ksUser = $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER
    $ksPass = $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
    if (-not $ksUser -or -not $ksPass) {
        Write-Error "Release signing requires env vars GODOT_ANDROID_KEYSTORE_RELEASE_USER and GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"
        exit 1
    }
    if (-not (Test-Path "$ProjectPath\keystore\radzone-release.jks")) {
        Write-Error "Release keystore not found: keystore\radzone-release.jks"
        exit 1
    }
    Write-Host "  [OK] Release keystore: keystore\radzone-release.jks (creds from env)" -ForegroundColor Green

    # Inject credentials into a temp copy; never persist them.
    # Godot 4.7.2 reads unprefixed keys: keystore/release_user, keystore/release_password.
    # Patch ONLY the "Android Release" preset section (the global regex used to hit all presets).
    $lines = (Get-Content $presetsFile -Raw) -split "`r?`n"
    $inRelease = $false
    $patchedUser = $false
    $patchedPass = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\[preset\.\d+\]$') { $inRelease = $false; continue }
        if ($lines[$i] -eq 'name="Android Release"') { $inRelease = $true; continue }
        if ($inRelease -and $lines[$i] -match '^keystore/release_user=') {
            $lines[$i] = 'keystore/release_user="' + $ksUser + '"'
            $patchedUser = $true
        }
        if ($inRelease -and $lines[$i] -match '^keystore/release_password=') {
            $lines[$i] = 'keystore/release_password="' + $ksPass + '"'
            $patchedPass = $true
        }
    }
    if (-not ($patchedUser -and $patchedPass)) {
        Write-Error "export_presets.cfg: keystore/release_user or keystore/release_password missing in the 'Android Release' preset"
        exit 1
    }
    Copy-Item $presetsFile "$presetsFile.orig" -Force
    Set-Content -Path $presetsFile -Value ($lines -join "`n") -NoNewline
    $restorePresets = $true
}

# --- export ---------------------------------------------------------------
$outputDir = Split-Path $OutputPath -Parent
if (-not (Test-Path $outputDir)) { New-Item -ItemType Directory -Path $outputDir -Force | Out-Null }
if (Test-Path $OutputPath) { Remove-Item $OutputPath -Force }

$logFile = Join-Path $env:TEMP "radzone_export_$BuildType.log"
$cmd = @(
    $GodotPath, "--headless",
    "--rendering-driver", "opengl3",
    "--rendering-method", "gl_compatibility",
    "--path", $ProjectPath,
    $ExportFlag, $ExportPreset, $OutputPath
)

Write-Host ""
Write-Host "Exporting..." -ForegroundColor Yellow
Write-Host "  $($cmd -join ' ')" -ForegroundColor DarkGray

$prevEap = $ErrorActionPreference
$ErrorActionPreference = "Continue"   # PS 5.1 turns native stderr into terminating errors otherwise
try {
    $exportLog = & $cmd[0] $cmd[1..($cmd.Length - 1)] 2>&1 | ForEach-Object { "$_" }
    $exitCode = $LASTEXITCODE
} finally {
    $ErrorActionPreference = $prevEap
    if ($restorePresets) {
        Move-Item "$presetsFile.orig" $presetsFile -Force
        Write-Host "  [OK] export_presets.cfg restored (credentials not persisted)" -ForegroundColor Green
    }
}
if ($exportLog) { $exportLog | Set-Content -Path $logFile -Encoding UTF8 }

if ($exitCode -ne 0) {
    Write-Host ""
    Write-Host "Export failed (exit $exitCode). Last errors:" -ForegroundColor Red
    Select-String -Path $logFile -Pattern "ERROR|error|Failed|failed" | Select-Object -Last 15 |
        ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
    exit $exitCode
}
if (-not (Test-Path $OutputPath)) {
    Write-Error "Export reported success but package is missing: $OutputPath"
    exit 1
}

# --- verify ---------------------------------------------------------------
# Some Android SDK tools write warnings to stderr; do not let PS 5.1 treat
# them as terminating errors.
$ErrorActionPreference = "Continue"
Write-Host ""
Write-Host "Verifying package..." -ForegroundColor Yellow

$sizeMB = [math]::Round((Get-Item $OutputPath).Length / 1MB, 2)
$sha = (Get-FileHash $OutputPath -Algorithm SHA256).Hash
Write-Host "  [OK] $OutputPath" -ForegroundColor Green
Write-Host "  [OK] Size: $sizeMB MB" -ForegroundColor Green
Write-Host "  [OK] SHA256: $sha" -ForegroundColor Green

if ($OutputPath -like "*.apk" -and (Test-Path $ApkSigner)) {
    & $ApkSigner verify --verbose $OutputPath 2>&1 | Select-String -Pattern "Verified using|Signer #1 certificate DN|Number of signers" |
        ForEach-Object { Write-Host "  $_" -ForegroundColor Green }
}

if (Test-Path $Aapt2) {
    Write-Host ""
    Write-Host "Package info:" -ForegroundColor Yellow
    & $Aapt2 dump badging $OutputPath 2>$null |
        Select-String -Pattern "package:|versionCode|versionName|application-label:|launchable-activity:|target-sdk-version:|native-code:" |
        ForEach-Object { Write-Host "  $($_.Line.Trim())" -ForegroundColor Gray }
}

if (-not $SkipDeviceCheck) {
    Write-Host ""
    Write-Host "Connected devices:" -ForegroundColor Yellow
    $devices = & "$env:ANDROID_HOME\platform-tools\adb.exe" devices
    if ($devices -match '\w+\s+device$') {
        $devices | Where-Object { $_ -match '\w+\s+device$' } | ForEach-Object { Write-Host "  $_" -ForegroundColor Green }
        Write-Host "  Install: adb install -r `"$OutputPath`"" -ForegroundColor Cyan
    } else {
        Write-Host "  none (install later: adb install -r `"$OutputPath`")" -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "BUILD SUCCESSFUL - $BuildType - $sizeMB MB - $sha" -ForegroundColor Green
exit 0
