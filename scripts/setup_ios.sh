#!/usr/bin/env bash
set -euo pipefail

FLAVOR="${FLAVOR:-stg}"

flutter create . --platforms=ios --org id.nuwopos --project-name nuwopos_mobile

PLIST="ios/Runner/Info.plist"

if [ "$FLAVOR" = "dev" ]; then
  APP_NAME="NuwoPos Dev"
elif [ "$FLAVOR" = "stg" ]; then
  APP_NAME="NuwoPos Stg"
else
  APP_NAME="NuwoPos"
fi

/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName $APP_NAME" "$PLIST" 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string $APP_NAME" "$PLIST"

/usr/libexec/PlistBuddy -c "Add :NSCameraUsageDescription string Digunakan untuk mengambil foto selfie saat absensi." "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :NSPhotoLibraryUsageDescription string Digunakan untuk memilih foto saat absensi." "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :NSLocationWhenInUseUsageDescription string Digunakan untuk memverifikasi lokasi cabang saat absensi." "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :NSBluetoothAlwaysUsageDescription string Digunakan untuk mencetak struk ke printer thermal Bluetooth." "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :NSBluetoothPeripheralUsageDescription string Digunakan untuk mencetak struk ke printer thermal Bluetooth." "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :UIBackgroundModes array" "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :UIBackgroundModes:0 string remote-notification" "$PLIST" 2>/dev/null || true

# Pastikan target minimum iOS 15.0 agar Firebase & plugin terbaru kompatibel
if [ -f ios/Flutter/AppFrameworkInfo.plist ]; then
  /usr/libexec/PlistBuddy -c "Set :MinimumOSVersion 15.0" ios/Flutter/AppFrameworkInfo.plist 2>/dev/null || true
fi
if [ -f ios/Podfile ]; then
  sed -i '' "s/^# *platform :ios, .*/platform :ios, '15.0'/" ios/Podfile || true
  sed -i '' "s/^platform :ios, .*/platform :ios, '15.0'/" ios/Podfile || true
fi

if [ -n "${GOOGLE_SERVICE_INFO_PLIST_BASE64:-}" ]; then
  echo "$GOOGLE_SERVICE_INFO_PLIST_BASE64" | base64 --decode > ios/Runner/GoogleService-Info.plist
elif [ -f GoogleService-Info.plist ]; then
  cp GoogleService-Info.plist ios/Runner/GoogleService-Info.plist
elif [ -f firebase/GoogleService-Info.plist ]; then
  cp firebase/GoogleService-Info.plist ios/Runner/GoogleService-Info.plist
fi
