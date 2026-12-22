# Phase 10 QA Report — Edufyi HR GPS Companion & Backend Integration

**Date:** 2026-12-05  
**App Version:** `1.0.0+1` (`com.edufyi.hr_gps_companion`)  
**Backend:** Edufyi HR ONE Node.js 24 + Express + MongoDB 8 (`e:\hr dashbord`)  

---

## Executive Readiness Verdict

> **STATUS: INTERNAL QA APK BUILT & ALL UNIT/BACKEND TESTS PASSED; NOT YET CLEARED FOR PRODUCTION ROLLOUT PENDING RELEASE KEYSTORE SIGNING & PHYSICAL OEM FIELD QA**

Eclipse Temurin JDK 17 (`17.0.21.10002`), Flutter `3.50.2` (Dart `3.14.2`), and Android SDK (`platforms/android-34`, `android-35`, `android-36`, `build-tools/36.0.0`, `cmake/3.22.1`) have been installed on this workstation. All 25 Flutter unit/widget tests pass (`flutter analyze --no-fatal-infos`: 0 errors, 0 warnings), and the debug QA APK (`app-debug.apk`, `151.27 MB`) built cleanly. **Signed `--release` APK generation (`android/key.properties` keystore) and physical OEM handset testing across Samsung, Xiaomi/Redmi, Vivo, Oppo, OnePlus, and Motorola remain required before production release.**

---

## 1. Passed Tests & Observed Verification Results

### A. Static, Flutter SDK & Build Verification
| Check | Target | Result |
| :--- | :--- | :--- |
| `flutter analyze --no-fatal-infos` | `e:\edufyi_hr_gps_companion` | **PASSED** (`0` errors, `0` warnings; `31` SDK info hints) |
| `flutter test --no-pub` (`auth_and_device`, `background_tracking`, `location_engine`, `offline_sync_engine`, `widget_test`) | All `5` suites (`25` test cases) | **PASSED** (`00:03 +25: All tests passed!`) |
| Debug QA APK Compilation (`flutter build apk --debug --dart-define=APP_ENV=qa`) | `build\app\outputs\flutter-apk\app-debug.apk` | **PASSED** (`151.27 MB`, SHA-256 `0650C29C30C326291FB9AF0BD8496B68B8742A21105EB3B3EB27AB77F99BABBE`, verified Android Debug cert via `apksigner`) |
| Production Frontend Bundle (`npm run build` / Vite `v8.3.5`) | `e:\hr dashbord` (`2587` modules transformed) | **PASSED** (`exit code 0`, `dist/` built in `5.92s`) |
| cPanel Deployment Archive Packaging (`scripts/build_deployment_zips.py`) | `edufyi-hr-code-update.zip` (`261` files), frontend & backend zips | **PASSED** (`exit code 0`) |

### B. Phase 08–10 Backend, Security, Scenario & HR Web Regression Tests (Live MongoDB 8)
Executed via `node --input-type=module` against real Express app routes, real `GpsDeviceSession`, `GpsLocationSession`, `GpsLocationEvent`, `OutsidePremisesLog`, `AuditLog`, and live MongoDB 8 (`127.0.0.1:27017` disposable test DBs dropped on exit):

| Test Category / Scenario | Result | Evidence |
| :--- | :--- | :--- |
| **#9 Employee punches out** (`check-out` -> `/gps/sessions/status`) | **PASSED** | `shouldStopTracking=true`, `reasonCode=PUNCHED_OUT`, `session.status=stopped` |
| **#10 Employee logs out** (`/gps/devices/logout` -> `/gps/devices/session`) | **PASSED** | Revokes `sessionJti`, sets device `logged_out`, subsequent check returns `401` |
| **#12 Duplicate GPS events** (`100`-event batch replay) | **PASSED** | First upload: `acceptedIds=100`; replay: `acceptedIds=0`, `duplicateIds=100` |
| **#13 Poor GPS accuracy & Mock rejection** (`accuracy: 110m`, `isMocked: true`) | **PASSED** | Mock rejected (`MOCK_LOCATION_REJECTED`); poor accuracy marked `uncertain` with zero false outside exit |
| **Phase 08 Geofencing** (multi-office, boundary drift hysteresis, out-of-order delayed backfill, overlapping sessions) | **PASSED** | `MEMORY_PHASE08_OK`, `MONGO_PHASE08_OK (closedTrips=2, events=17, hrAudits=1)` |
| **Phase 09 RBAC + SSE** (`/gps/admin/overview`, team vs org scope, SSE `data: gps_changed`) | **PASSED** | `MEMORY_PHASE09_OK`, `MONGO_PHASE09_OK (dashboardAudits=2)` |
| **Security Matrix** (401 unauth/invalid JWT, `403 HTTPS_REQUIRED` in prod, `403 EMPLOYEE_ID_MISMATCH`, `403` cross-employee/team isolation) | **PASSED** | `ALL_PHASE10_BACKEND_WEB_SECURITY_TESTS_PASSED` |
| **Original HR Web App Regression** (`health`, `auth/login`, `auth/me`, `employees`, `attendance/config`, `verify`, `check-in`, `today`, `self`, `check-out`) | **PASSED** | All core endpoints returned expected `200` responses; zero modifications to legacy punch/payroll calculations |

### C. Measured Backend Performance & MongoDB Storage Growth (`METRICS_QA`)
Observed directly on local Windows host (`127.0.0.1` HTTP + MongoDB 8):
- `POST /api/v1/auth/login`: **`75.0 ms`**
- `POST /api/v1/gps/devices/register`: **`17.5 ms`**
- `POST /api/v1/gps/sessions/start`: **`29.4 ms`**
- `POST /api/v1/gps/events/batch` (100 new events + geofence transitions): **`538.9 ms`** (`~5.4 ms/event`)
- `POST /api/v1/gps/events/batch` (100 duplicate events): **`153.3 ms`**
- `GET /api/v1/gps/dashboard/status`: **`20.2 ms`**
- `GET /api/v1/gps/admin/overview`: **`64.0 ms`**
- Measured average MongoDB `location_events` BSON size: **`698 bytes/event`** -> estimated **`1,963 KB` (~`1.92 MB`) per employee/day** at 2,880 fixes/day (`30s` interval), automatically bounded by the `90d` TTL index on `expiresAt`.

---

## 2. Remaining Tests / Pending Items Before Production Rollout

| Item | Status | Reason / Blocker |
| :--- | :--- | :--- |
| Signed Release `.apk` compilation (`flutter build apk --release`) | **PENDING KEYSTORE** | Production keystore (`android/key.properties` & `.jks`) not generated yet (debug QA APK built cleanly) |
| OEM Device Matrix (Samsung, Xiaomi/Redmi, Vivo, Oppo, OnePlus, Motorola) | **PENDING HARDWARE** | Physical OEM handsets & `adb` devices not connected |
| Scenarios #1–#8, #11, #14 on physical Android hardware (30-min lock, minimized app, browser closed, offline disconnect/reconnect on phone, GPS toggle, Battery Saver, permission revoke runtime dialog, swipe/process kill, device reboot, backend 5xx retry & battery drain/SQLite MB/network KB measurements) | **PENDING HARDWARE** | Requires installing `app-debug.apk` / release APK on physical Android 6–15 handsets |

---

## 3. Known Limitations & Mitigations
1. **Android 15 `BOOT_COMPLETED` Location FGS Restriction:** Android 15 (API 35+) prohibits launching a `location` foreground service directly from `BOOT_COMPLETED`. `TrackingBootReceiver` handles this safely by attempting restart on Android `< 15` (with background location permission) and posting an actionable notification on Android 15+ / strict OEMs so employees resume in one tap.
2. **OEM Background Kill Policies:** Xiaomi MIUI/HyperOS, Vivo Funtouch, Oppo ColorOS, OnePlus OxygenOS, and Samsung Sleeping Apps may suspend apps unless the employee grants **Unrestricted** battery / **Autostart** per [RELEASE_AND_DEPLOYMENT.md](./RELEASE_AND_DEPLOYMENT.md).
3. **JWT Revocation Persistence Across Server Restarts:** Existing `auth.revokedTokens` on core `/auth/*` endpoints is in-memory (`Set`), clearing on Node restart. Companion `/api/v1/gps/*` endpoints mitigate this by checking persisted `sessionJti` and device `status` in MongoDB (`device_registrations`).
4. **UI Viewport Verification:** HR web GPS panels built cleanly in Vite, but interactive visual/DOM testing at mobile breakpoints on a live Chromium browser has not been executed yet.

---

## 4. Sign-Off Gate Checklist (Remaining Steps Before Production Distribution)
1. Install `build\app\outputs\flutter-apk\app-debug.apk` on Samsung, Xiaomi/Redmi, Vivo, Oppo, OnePlus, and Motorola phones and complete the physical device scenarios (#1–#8, #11, #14) + measure `% battery/hr` and `SQLite DB` size.
2. Generate `android/edufyi-hr-release.jks` + `android/key.properties` and build the signed production APK (`flutter build apk --release --dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://edufyione.edufyitech.in/api/v1`).
