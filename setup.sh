#!/usr/bin/env bash
# One-time setup on macOS / Linux. Run from this folder:  bash setup.sh
set -e
cd "$(dirname "$0")"

flutter create . --org com.nabigha --project-name lecture_notes --platforms android

cp android_overlay/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
KT=android/app/src/main/kotlin/com/nabigha/lecture_notes
mkdir -p "$KT"
cp android_overlay/MainActivity.kt android_overlay/RecordingService.kt "$KT/"

G=android/app/build.gradle.kts
[ -f "$G" ] || G=android/app/build.gradle
sed -i.bak -E 's/minSdk( =|Version)? *flutter\.minSdkVersion/minSdk = 24/' "$G" && rm -f "$G.bak"

rm -f test/widget_test.dart
flutter pub get

echo
echo "Done. Connect your phone with USB debugging on, then run:"
echo "  flutter run --release        (installs straight to the phone)"
echo "  flutter build apk --release  (APK in build/app/outputs/flutter-apk/)"
