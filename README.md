# Edufyi HR GPS Companion

Independent Android companion application built with **Flutter**, **Riverpod**, **GoRouter**, **Dio**, **FlutterSecureStorage**, **Geolocator**, **PermissionHandler**, and **sqflite** for **Edufyi HR ONE** (`https://edufyione.edufyitech.in`).

## Implemented Scope (Phases 01–10)
- **Authentication & Device Binding:** Employee sign-in against `/api/v1/auth/login`, JWT validation, `employeeId` verification, and installation UUID binding in `device_registrations`.
- **Foreground Location Engine:** Runtime permission handling, GPS service detection, accuracy threshold gating (`<= 50m`), mock-location rejection, and configurable polling intervals (default `30s`).
- **Android Foreground Service:** Persistent `ForegroundLocationService` (`foregroundServiceType="location"`) with connectivity monitoring, battery-saver detection, `START_STICKY` OS restart handling, and `TrackingBootReceiver` recovery prompt on reboot.
- **Offline SQLite Sync Engine:** Local persistent event queue (`sqflite`), connectivity-triggered uploads, exponential backoff, batch ingestion (`/api/v1/gps/events/batch`), server idempotency (`eventId`), and retention limits.
- **Release Hardening:** R8 shrinking/obfuscation (`proguard-rules.pro`), strict HTTPS-only `network_security_config.xml` for production hosts, and Gradle release signing enforcement (`android/key.properties`).

## Quick Build & Verification (Requires Flutter SDK + Android SDK + JDK 17)
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release \
  --dart-define=APP_ENV=production \
  --dart-define=API_BASE_URL=https://edufyione.edufyitech.in/api/v1
```

See [docs/RELEASE_AND_DEPLOYMENT.md](docs/RELEASE_AND_DEPLOYMENT.md) for keystore setup, OEM permissions, installation, and [docs/PHASE10_QA_REPORT.md](docs/PHASE10_QA_REPORT.md) for exact verified vs pending QA status.
