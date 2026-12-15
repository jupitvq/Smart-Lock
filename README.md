# Lock Manager — Smart Padlock Control App

A full-stack **Lock Manager** application for smart padlocks built with **Firebase Authentication + Cloud Firestore** (free **Spark** plan, no Cloud Functions), a **React + Vite + Park UI** web console, and a **Flutter (FlutterFire + Material 3)** mobile app.

## Live Deployment (Firebase Spark Plan)
- **Web App (Firebase Hosting)**: https://smart-padlock-e4b34.web.app
- **Android APK (GitHub Releases)**: https://github.com/jupitvq/Smart-Lock/releases
- **Demo Credentials**: `test@example.com` / `password`
- **Firebase Project**: `smart-padlock-e4b34` (Spark plan — Authentication + Cloud Firestore + Hosting)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/web-dashboard-dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/web-dashboard-light.png" />
    <img src="docs/screenshots/web-dashboard-light.png" alt="Lock Manager — Smart Padlock Web Console" width="100%" />
  </picture>
</p>

---

## App Screenshots

> All images below use responsive inline wrapping so they adapt cleanly across wide desktop monitors, tablets, and mobile screens on GitHub (click any screenshot to view full resolution).

### Web Console — React + Vite + Park UI + Lucide

<p align="center">
  <img src="docs/screenshots/web-dashboard-light.png" alt="Web Dashboard — Light Mode" title="Web Dashboard — Light Mode" width="410" />
  <img src="docs/screenshots/web-dashboard-dark.png" alt="Web Dashboard — Dark Mode" title="Web Dashboard — Dark Mode" width="410" />
</p>
<p align="center">
  <sub><strong>1. Padlocks Dashboard (Light &amp; Dark Mode)</strong> — Real-time fleet overview, low-battery &amp; OTA banners, search/filter bar, varied signal strengths, and double-click-protected toggle buttons.</sub>
</p>

<p align="center">
  <img src="docs/screenshots/web-detail-health-share.png" alt="Padlock Detail — Hardware Component Health & Shared Access" title="Hardware Component Health & Shared Access" width="410" />
  <img src="docs/screenshots/web-activity-calendar.png" alt="Recent Activity & Audit Log with Park UI DatePicker Calendar" title="Recent Activity & Park UI Calendar" width="410" />
</p>
<p align="center">
  <sub><strong>2. Hardware Health, Shared Access &amp; Sortable Activity Calendar</strong> — Model-specific subsystem diagnostics, multi-user access sharing, and comprehensive audit log with Park UI <code>DatePicker</code> activity dots, 6 sort modes, and CSV export.</sub>
</p>

<p align="center">
  <img src="docs/screenshots/web-automations.png" alt="Automations & Schedules Hub (IF X WHEN Y THEN Z)" title="Automations & Schedules Hub" width="410" />
  <img src="docs/screenshots/web-notifications.png" alt="Notifications Center with Mark as Read & Live Simulators" title="Notifications Center" width="410" />
</p>
<p align="center">
  <sub><strong>3. Automations Hub &amp; Notifications Center</strong> — Recurring Auto-Lock/Auto-Unlock schedules, conditional <code>IF X WHEN Y THEN Z</code> rules with Live Runner, and unread-tracked security/offline/battery alerts.</sub>
</p>

### Mobile App — Flutter + Material 3 + Poppins + Material Symbols

<p align="center">
  <img src="docs/screenshots/mobile-padlocks.png" alt="Mobile — Padlocks Grid" title="Padlocks Grid" width="255" />
  <img src="docs/screenshots/mobile-detail.png" alt="Mobile — Padlock Detail & Controls" title="Padlock Detail & Controls" width="255" />
  <img src="docs/screenshots/mobile-activity.png" alt="Mobile — Recent Activity, Calendar & Sort" title="Recent Activity, Calendar & Sort" width="255" />
</p>
<p align="center">
  <img src="docs/screenshots/mobile-automations.png" alt="Mobile — Schedules & IF-THEN Automations" title="Schedules & IF-THEN Automations" width="255" />
  <img src="docs/screenshots/mobile-notifications-dark.png" alt="Mobile — Notifications Center (Dark Mode)" title="Notifications Center (Dark Mode)" width="255" />
</p>
<p align="center">
  <sub><strong>Mobile Views (left to right):</strong> Padlocks Grid &amp; Fleet Summary · Radial Lock Control &amp; Model Features · Sortable Recent Activity + Material 3 Calendar · Schedules &amp; <code>IF-WHEN-THEN</code> Automations · Notifications Center in Dark Mode.</sub>
</p>

---

## Features Implemented

### Firebase Backend (`firestore.rules`, `scripts/`)
- **Email & Password Authentication** via Firebase Auth (sign-in, profile display name update, and password change).
- **Strict Firestore Security Rules** ([firestore.rules](firestore.rules)):
  - Only signed-in users can read and write.
  - `status` must be `"locked"` or `"unlocked"`.
  - `battery` must be a number between `0` and `100`.
  - `serial` must match `^LK[0-9]{6}$` (e.g., `LK000123`).
  - `activities` enforce `action`, `by == request.auth.uid`, and immutability (`update`, `delete` denied).
  - Top-level catch-all denies any path outside `locks/{lockId}` and `locks/{lockId}/activities/{activityId}`.
- **Atomic Batched Writes**: every manual lock/unlock and automated lock/unlock updates `locks/{lockId}` and inserts an immutable audit entry in `locks/{lockId}/activities/{activityId}` in a single Firestore batch.
- **Seed Scripts**:
  - Local Emulator: [scripts/seed.mjs](scripts/seed.mjs) (`npm run seed` / `npm run seed:reset`).
  - Live Firebase Spark Project: [scripts/seed-live.mjs](scripts/seed-live.mjs) (`npm run seed:live` — uses the Client SDK under `test@example.com` / `password`, requiring no service account key).
  - Seeds **8 smart padlocks across 6 hardware models** (3 under 20% battery: `14%`, `8%`, `17%`), varied signal strengths, multi-day activity histories, shared access users, and scheduled/IF-THEN automation rules.

### Web App (`web/`)
- Built with **Park UI** (`@ark-ui/react` + **Panda CSS**) and **Lucide** icons (`lucide-react`).
- **Padlocks Dashboard**: real-time fleet overview (`onSnapshot`), search by name/serial/zone/model, status/low-battery/firmware filters, varied signal strength badges, red low-battery indicators (`< 20%`), concise firmware update notices (`Firmware vX.X.X available`), double-click prevention + actuator cooldowns, Park UI Toast notifications, and **Factory-New Auto-Pair Radar + Manual Add Lock** modal with inline validation.
- **Padlock Detail Page**:
  - Inline security alert banners (`Wrong PIN`, `Tamper Alert`, `Offline`) with 1-click **Clear / Dismiss / Reconnect**.
  - **Model-Adaptive Smart Controls** across 6 smart padlock models (`AirShackle UWB Pro`, `TapLock Bio Pro`, `CargoLock Fleet Pro`, `Helios Solar Padlock`, `Titan Boron Vault`, `LockCore Mini`).
  - **Hardware Component Health** per model (Battery Cell Health capacity/voltage/cycles, Shackle Solenoid, UWB chip, Touch ID, NFC coil, 3-Axis Shock Sensor, LTE-M, GPS, Solar Trickle Strip, IP68 Moisture, Boron Shackle, 110 dB Siren, LoRaWAN, BLE 5.3).
  - **Shared Access**: grant Admin / Operator / Guest access with expiration (`24 hours`, `7 days`, `30 days`, `Permanent`), copy invite, and revoke — synced via Firestore.
  - **Device Configuration & OTA Firmware**: rename padlock, assign site zone, 4-stage OTA firmware update (`≥20%` battery guard), hardware self-test, smooth step-by-step battery recharge simulation, and unpair.
  - **Comprehensive Recent Activity & Audit Log**: summary stats, search, action/trigger/time filters, **Park UI `DatePicker` Calendar** (single date or range + green activity dots on dates with events), 6 sort modes (Newest, Oldest, Locked first, Unlocked first, Method A–Z, Actor A–Z), and **Export CSV**.
- **Automations & Schedules Hub (`/automations`)**: create recurring Auto-Lock/Auto-Unlock schedules or conditional **IF X WHEN Y THEN Z** rules (including overnight time windows like `22:00–06:00`), 1-click preset templates, Live Auto-Runner, Evaluate Matching, and Run Now.
- **Notifications (`/alerts`) & Account Settings (`/account`)**: security/offline/battery/system alerts with **Unread** filter, **Mark as Read / Unread**, **Mark All Read**, unread-only tab badge, plus display name, password update, theme toggle, and alert category preferences.
- **Performance & Loading UX**: **Park UI `Skeleton`** loading states across Padlocks, Detail, Activity, Automations, and Notifications; **Firestore IndexedDB persistent multi-tab cache** for near-instant refreshes; and **React `lazy` route code-splitting**.
- **Dark Mode**: persisted light/dark mode switch across all pages.

### Mobile App (`mobile/`)
- Clean **Android Material 3** interface (`package:material_ui/material_ui.dart`) using **Poppins** typography (`google_fonts`) and **Material Symbols Rounded** (`material_symbols_icons`).
- Clean 4-tab docked Material 3 `NavigationBar`:
  1. **Padlocks**: compact responsive padlock grid, fleet summary bar, zone/low-battery/firmware filters, quick atomic toggle with cooldown, and real-time sync.
  2. **Notifications**: unread-only badge count, `Unread` filter, `Mark all read`, per-item read toggle, live incident simulator, and 1-tap `Clear` / `Dismiss` / `Reconnect`.
  3. **Pair**: factory-new BLE/Matter/UWB padlock auto-pair radar + manual Add Lock by model.
  4. **Automations**: `Schedules & IF-THEN` rule hub (Material 3 bottom sheet rule builder with time pickers & live formula preview + Run Matching) and `Quick Scenes` (Site Lockdown, After-Hours Guard, Rotate Courier PINs, Fleet Telemetry).
- **Lock Detail Screen**: inline `Wrong PIN` / `Tamper` / `Offline` clear banners, radial status & battery dial with single circular cooldown ring, model-adaptive controls, **Hardware Health & Shared Access**, **Per-Padlock Schedules & Automations**, **Device & OTA Firmware** (with smooth simulated charging), and **Comprehensive Recent Activity** with **Material 3 Calendar (`showDateRangePicker`)**, multi-chip filters, search, and 6 sort modes.
- **Account Settings & In-App Update Checker**: profile display name, password update, Dark Mode toggle, alert preferences, and automatic **In-App Update Checker** against Firebase Hosting's `/app-version.json` manifest (with changelog modal & one-tap GitHub Release APK download).
- Dedicated **Material 3 Shimmer Skeleton** loading states plus **Empty** and **Error** (offline / no internet + Retry) states throughout.

---

## Project Structure

```text
Smart-Lock/
├── .github/workflows/
│   └── release-apk.yml          # Builds Android Release APK & publishes GitHub Release
├── docs/screenshots/            # Responsive Web & Mobile screenshots embedded in README
├── firebase.json                # Firebase Emulator Suite + Hosting config
├── .firebaserc                  # Active Firebase project alias
├── firestore.rules              # Firestore security rules
├── firestore.indexes.json       # Firestore index configuration
├── package.json                 # Root scripts & Firebase tooling
├── scripts/
│   ├── seed.mjs                 # Seed / reset local Firebase Emulator
│   └── seed-live.mjs            # Seed live Firebase Spark project via Client SDK
├── tests/
│   └── firestore.rules.test.mjs # Automated Firestore rules unit tests
├── web/                         # React + Vite + TypeScript + Park UI (Panda CSS) + Lucide
└── mobile/                      # Flutter + FlutterFire + Material 3 + Poppins + Material Symbols
```

---

## How to Run Locally (Firebase Emulator Suite)

### Prerequisites
- **Node.js** 20+ and **npm**
- **Java JDK 21** (required by the Firebase Firestore Emulator)
- **Flutter SDK** 3.x

### 1. Install Dependencies
```bash
npm run install:all
cd mobile && flutter pub get && cd ..
```

### 2. Start the Firebase Emulator Suite
```bash
npm run emulators
```
- Auth Emulator: `http://127.0.0.1:9099`
- Firestore Emulator: `http://127.0.0.1:8080`
- Emulator UI: `http://127.0.0.1:4000`

### 3. Seed Sample Data
```bash
npm run seed:reset
```
Login credentials: `test@example.com` / `password`

### 4. Run the Web App
```bash
npm run dev:web
```
Open `http://localhost:5173`.

### 5. Run the Mobile App (Flutter)
```bash
cd mobile
flutter run
```
**Browser Preview (without Android Emulator):**
```bash
cd mobile
flutter build web --pwa-strategy=none
npx serve build/web -l 8085
```
Open `http://localhost:8085`.

### 6. Run Verification & Tests
```bash
npm run test:rules
npm run build:web
cd mobile && flutter analyze && flutter test
```

---

## Deploying to Live Firebase (Spark Plan) & GitHub Release APK

### 1. Sign in & Select Your Firebase Spark Project
```bash
npx firebase login
npx firebase use <your-firebase-project-id>
```
Ensure **Authentication (Email/Password)** and **Cloud Firestore** are enabled in the Firebase Console (Spark free plan).

### 2. Configure Production Keys
- Create `web/.env.production.local` with `VITE_USE_EMULATOR=false` and your Firebase Web App credentials (`VITE_FIREBASE_*`).
- Update `mobile/lib/firebase_options.dart` with your project's Web & Android Firebase options (or run `flutterfire configure`).

### 3. Deploy Firestore Rules + Web App to Firebase Hosting & Seed
```bash
npm run deploy:firebase
npm run seed:live
```

### 4. Build & Share Android Release APK via GitHub Release
Push a version tag (or run the **Build & Release Android APK** workflow manually in GitHub Actions):
```bash
git tag v1.0.0
git push origin v1.0.0
```
GitHub Actions compiles `smart-lock-manager.apk` (`flutter build apk --release --dart-define=USE_EMULATOR=false`) and attaches it automatically to the **GitHub Release**.

---

## Main Design Decisions

1. **Spark-Plan-Only Serverless Architecture**: Both Web and Mobile communicate directly with Firebase Auth and Cloud Firestore with zero Cloud Functions or custom backend servers, staying 100% within Firebase's free Spark tier.
2. **Atomic Batched Writes for State + Audit Consistency**: Every manual and automated lock/unlock executes in a single Firestore `writeBatch` (`locks/{lockId}` update + `locks/{lockId}/activities/{activityId}` create), guaranteeing state changes and audit logs never drift.
3. **Extensible, Defense-in-Depth Firestore Rules**: `firestore.rules` validates required fields via `hasAll` (preserving strict schema enforcement on `name`, `serial`, `status`, `battery`, `updatedAt`, `action`, `by == request.auth.uid`, and immutable activities) while allowing additive fields (`model`, `zone`, `firmware`, `signalStrength`, `online`, `failedAttempts`, `tamperAlert`, `sharedUsers`, `automations`, and rich activity telemetry) without extra collections.
4. **Double-Click / Double-Tap Prevention & Cooldowns**: In-flight refs/sets plus actuator cooldown rings prevent duplicate batched writes on rapid taps.
5. **Cross-Client Real-Time Sync & Offline Resilience**: Both Web (`onSnapshot`) and Mobile (`.snapshots()`) stay instantly synchronized; offline padlocks block remote toggles/OTA cleanly until reconnected, and Flutter Web forces long-polling against the local HTTP/1.1 emulator so concurrent tabs never hit browser socket stalls.
6. **Client-Side Automation Engine**: Schedules and `IF X WHEN Y THEN Z` rules are persisted on each padlock document and evaluated client-side (supporting overnight windows and manual test runs), delivering automation capabilities without requiring paid Cloud Functions.

---

## What I Would Improve With More Time

- **Server-Side Scheduled Execution & Push Notifications**: Move time-based automation triggers and FCM push notifications to a scheduled backend worker when upgrading beyond Spark.
- **Database-Level Unique Serials & RBAC**: Enforce unique `serial` numbers via a transactional `serials/{serial}` index and enforce `sharedUsers` roles (`admin` / `operator` / `guest`) directly inside Firestore Security Rules.
- **True Cursor Pagination**: Add Firestore `startAfterDocument` pagination for audit histories exceeding 50 events.
- **End-to-End Automated Tests**: Add Playwright E2E tests for the Web Console and Flutter integration tests covering real-time cross-client lock sync.

---

## How AI Tools Were Used

An AI coding assistant (**Antigravity**) was used iteratively throughout the session to:
- Inspect the local toolchain (Node, Java, Flutter) and scaffold the Firebase + React/Vite + Flutter monorepo.
- Author and verify `firestore.rules` alongside automated `@firebase/rules-unit-testing` tests (`tests/firestore.rules.test.mjs`).
- Build the Web UI using **Park UI** (`@ark-ui/react` + Panda CSS) and **Lucide** icons, including the `DatePicker` calendar, activity sorting/export, and automation builder.
- Design and refine the Flutter **Material 3** mobile UI (`material_ui`, Poppins, Material Symbols), debug Flutter Web emulator auth bootstrap behavior, and maintain unit/widget test coverage (`flutter analyze`, `flutter test`).
- Set up the live seed script (`scripts/seed-live.mjs`) and GitHub Actions Android Release APK workflow (`.github/workflows/release-apk.yml`).
