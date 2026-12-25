#!/usr/bin/env bash
# Membuat folder android/ dan mengizinkan koneksi HTTP ke server. Cukup dijalankan sekali.
set -e
cd "$(dirname "$0")"
flutter create --platforms=android --org id.ac.polmanbabel --project-name smart_campus .
rm -f test/widget_test.dart   # contoh bawaan Flutter, tidak dipakai
M=android/app/src/main/AndroidManifest.xml
grep -q 'android.permission.INTERNET' "$M" || sed -i.bak 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$M"
grep -q 'usesCleartextTraffic' "$M" || sed -i.bak 's#<application#<application android:usesCleartextTraffic="true"#' "$M"
sed -i.bak 's#android:label="smart_campus"#android:label="Smart Aquaponics"#' "$M"
rm -f "$M.bak"
flutter pub get
flutter pub add firebase_core firebase_messaging
# FCM: letakkan google-services.json di folder mobile/
if [ -f google-services.json ]; then
  cp google-services.json android/app/
  grep -q google-services android/settings.gradle.kts || sed -i.bak '/id("com.android.application")/a\    id("com.google.gms.google-services") version "4.4.2" apply false' android/settings.gradle.kts
  grep -q google-services android/app/build.gradle.kts || sed -i.bak '/id("com.android.application")/a\    id("com.google.gms.google-services")' android/app/build.gradle.kts
fi
