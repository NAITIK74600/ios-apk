# Edufyi HR GPS Companion — Release, Signing & Deployment Guide

## 1. Build Configuration & Version Metadata
- **Package Name:** `edufyi_hr_gps_companion`
- **Android Application ID:** `com.edufyi.hr_gps_companion` (`com.edufyi.hr_gps_companion.debug` for debug builds)
- **Version:** `1.0.0+1` (`versionName: 1.0.0`, `versionCode: 1` in `pubspec.yaml`)
- **Min SDK:** Android 6.0 (`minSdk = 23`)
- **Java / Kotlin Toolchain:** Java 17 (`VERSION_17`), R8 code shrinking + resource shrinking enabled for `release`
- **Default Production Endpoint:** `https://edufyione.edufyitech.in/api/v1` (cleartext HTTP blocked for non-local hosts via `android/app/src/main/res/xml/network_security_config.xml`)

---

## 2. Generate Production Signing Keystore (One-Time Setup)
Never sign production APKs with the Android debug keystore. `android/app/build.gradle.kts` aborts release builds unless release signing credentials exist.

```bash
keytool -genkey -v \
  -keystore android/edufyi-hr-release.jks \
  -storetype PKCS12 \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias edufyi_companion_release
```

1. Copy `android/key.properties.example` to `android/key.properties` (both `android/key.properties` and `*.jks` are ignored in `.gitignore`).
2. Populate real keystore credentials in `android/key.properties` (or export `EDUFYI_KEYSTORE_PATH`, `EDUFYI_KEYSTORE_PASSWORD`, `EDUFYI_KEY_ALIAS`, `EDUFYI_KEY_PASSWORD` in CI/CD).

---

## 3. Build Signed Production APK
```bash
flutter clean
flutter pub get
flutter analyze
flutter test

# Universal signed release APK:
flutter build apk --release \
  --dart-define=APP_ENV=production \
  --dart-define=API_BASE_URL=https://edufyione.edufyitech.in/api/v1

# Or split-per-ABI APKs for smaller distribution size:
flutter build apk --release --split-per-abi \
  --dart-define=APP_ENV=production \
  --dart-define=API_BASE_URL=https://edufyione.edufyitech.in/api/v1
```

### Verify Signed Release Binary
```bash
# Output location: build/app/outputs/flutter-apk/app-release.apk
apksigner verify --verbose build/app/outputs/flutter-apk/app-release.apk
certutil -hashfile build/app/outputs/flutter-apk/app-release.apk SHA256
```

---

## 4. Installation Instructions (Android Phones)
1. Transfer the signed `app-release.apk` (with published SHA-256 checksum) via MDM or internal IT portal.
2. Enable **"Install unknown apps"** temporarily for the browser/file manager used to open the APK, then disable it after installation.
3. Open **Edufyi HR Companion**, verify the Employee ID displayed after login (`user.employeeId`), and complete **Register & Bind Device**.

---

## 5. Required Runtime Permissions & OEM Battery Setup
To keep background shift tracking working cleanly while minimized or screen-locked:

1. **Location Permission (Mandatory):** Select **"Allow while using app"**, then upgrade to **"Allow all the time"** (`ACCESS_BACKGROUND_LOCATION`) when prompted on Android 10+. Keep **"Use precise location"** (`ACCESS_FINE_LOCATION`) ON.
2. **Notifications (Android 13+):** Allow notifications so the mandatory visible foreground tracking status bar notification stays active.
3. **Device Location Services (GPS):** Keep system Location enabled during shift hours.
4. **OEM Background Battery Settings (Manufacturer Specific):**
   - **Samsung (One UI):** Settings -> Apps -> *Edufyi HR Companion* -> Battery -> **Unrestricted**. Add to *Never sleeping apps* under Device Care -> Battery -> Background usage limits.
   - **Xiaomi / Redmi (MIUI / HyperOS):** App info -> **Autostart ON**; Battery saver -> **No restrictions**. Lock app in Recents if needed.
   - **Vivo (Funtouch / OriginOS):** iManager -> App manager -> Autostart -> Enable *Edufyi HR Companion*; Settings -> Battery -> Background power consumption management -> **High background power usage**.
   - **Oppo (ColorOS):** App info -> Battery usage -> Allow **Background activity** & **Auto launch**.
   - **OnePlus (OxygenOS):** App info -> Battery usage -> Allow foreground & background activity -> Disable **Optimize battery use**.
   - **Motorola (MyUX / Hello UI):** App info -> App battery usage -> **Unrestricted**.
