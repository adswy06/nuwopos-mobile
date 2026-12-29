#!/usr/bin/env bash
set -euo pipefail

flutter create . --platforms=android --org id.nuwopos --project-name nuwopos_mobile

MANIFEST="android/app/src/main/AndroidManifest.xml"
sed -i 's/android:label="nuwopos_mobile"/android:label="@string\/app_name"/' "$MANIFEST"
grep -q 'android.permission.INTERNET' "$MANIFEST" || sed -i 's/<application/<uses-permission android:name="android.permission.INTERNET"\/>\n    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"\/>\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"\/>\n    <uses-permission android:name="android.permission.CAMERA"\/>\n    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"\/>\n    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"\/>\n    <uses-permission android:name="android.permission.BLUETOOTH"\/>\n    <uses-permission android:name="android.permission.BLUETOOTH_ADMIN"\/>\n    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT"\/>\n    <uses-permission android:name="android.permission.BLUETOOTH_SCAN"\/>\n    <application/' "$MANIFEST"

if [ -n "${GOOGLE_SERVICES_JSON_BASE64:-}" ]; then
  echo "$GOOGLE_SERVICES_JSON_BASE64" | base64 -d > android/app/google-services.json
elif [ -f google-services.json ]; then
  cp google-services.json android/app/google-services.json
elif [ -f firebase/google-services.json ]; then
  cp firebase/google-services.json android/app/google-services.json
fi

if [ -f android/app/google-services.json ]; then
  if [ -f android/settings.gradle.kts ] && ! grep -q 'com.google.gms.google-services' android/settings.gradle.kts; then
    sed -i '/com.android.application/ s/$/\n    id("com.google.gms.google-services") version "4.4.2" apply false/' android/settings.gradle.kts || true
  elif [ -f android/settings.gradle ] && ! grep -q 'com.google.gms.google-services' android/settings.gradle; then
    sed -i '/com.android.application/ s/$/\n    id "com.google.gms.google-services" version "4.4.2" apply false/' android/settings.gradle || true
  fi
  if [ -f android/app/build.gradle.kts ] && ! grep -q 'com.google.gms.google-services' android/app/build.gradle.kts; then
    sed -i '/com.android.application/ s/$/\n    id("com.google.gms.google-services")/' android/app/build.gradle.kts || true
  elif [ -f android/app/build.gradle ] && ! grep -q 'com.google.gms.google-services' android/app/build.gradle; then
    sed -i '/com.android.application/ s/$/\n    id "com.google.gms.google-services"/' android/app/build.gradle || true
  fi
fi

if [ -n "${ANDROID_KEYSTORE_BASE64:-}" ] && [ -n "${ANDROID_KEYSTORE_PASS:-}" ] && [ -n "${ANDROID_KEY_ALIAS:-}" ] && [ -n "${ANDROID_KEY_PASS:-}" ]; then
  echo "$ANDROID_KEYSTORE_BASE64" | base64 -d > android/app/release-keystore.jks
  cat > android/key.properties << EOF
storePassword=${ANDROID_KEYSTORE_PASS}
keyPassword=${ANDROID_KEY_PASS}
keyAlias=${ANDROID_KEY_ALIAS}
storeFile=release-keystore.jks
EOF
fi

if [ -f android/app/build.gradle.kts ]; then
  if [ -f android/key.properties ]; then
    cat >> android/app/build.gradle.kts << 'EOF'

import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
EOF
  fi
  cat >> android/app/build.gradle.kts << 'EOF'

android {
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "NuwoPos Dev")
        }
        create("stg") {
            dimension = "env"
            applicationIdSuffix = ".stg"
            resValue("string", "app_name", "NuwoPos Stg")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "NuwoPos")
        }
    }
}
EOF
elif [ -f android/app/build.gradle ]; then
  cat >> android/app/build.gradle << 'EOF'

android {
    flavorDimensions "env"
    productFlavors {
        dev {
            dimension "env"
            applicationIdSuffix ".dev"
            resValue "string", "app_name", "NuwoPos Dev"
        }
        stg {
            dimension "env"
            applicationIdSuffix ".stg"
            resValue "string", "app_name", "NuwoPos Stg"
        }
        prod {
            dimension "env"
            resValue "string", "app_name", "NuwoPos"
        }
    }
}
EOF
fi
