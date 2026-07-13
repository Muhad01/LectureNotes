# One-time setup on Windows. In this folder run:
#   powershell -ExecutionPolicy Bypass -File setup.ps1
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

flutter create . --org com.nabigha --project-name lecture_notes --platforms android

Copy-Item android_overlay\AndroidManifest.xml android\app\src\main\AndroidManifest.xml -Force
$kt = "android\app\src\main\kotlin\com\nabigha\lecture_notes"
New-Item -ItemType Directory -Force $kt | Out-Null
Copy-Item android_overlay\MainActivity.kt, android_overlay\RecordingService.kt $kt -Force

$g = "android\app\build.gradle.kts"
if (-not (Test-Path $g)) { $g = "android\app\build.gradle" }
(Get-Content $g -Raw) -replace 'minSdk( =|Version)? *flutter\.minSdkVersion', 'minSdk = 24' | Set-Content $g -NoNewline

Remove-Item test\widget_test.dart -ErrorAction SilentlyContinue
flutter pub get

Write-Host ""
Write-Host "Done. Connect your phone with USB debugging on, then run:"
Write-Host "  flutter run --release        (installs straight to the phone)"
Write-Host "  flutter build apk --release  (APK in build\app\outputs\flutter-apk\)"
