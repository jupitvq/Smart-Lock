# Lock Manager — Smart Padlock Control App

A full-stack **Lock Manager** application for smart padlocks built with **Firebase Authentication + Cloud Firestore** (free **Spark** plan, no Cloud Functions), a **React + Vite** web app, and a **Flutter (FlutterFire)** mobile app.

---

## Features Implemented

### Firebase Backend
- **Email & Password Authentication** via Firebase Auth.
- **Strict Firestore Security Rules** ([firestore.rules](firestore.rules)):
  - Only signed-in users can read and write.
  - `status` must be `"locked"` or `"unlocked"`.
  - `battery` must be a number between `0` and `100`.
  - `serial` must match `^LK[0-9]{6}$` (e.g., `LK000123`).
  - Activities validate `action`, enforce `by == request.auth.uid`, and prevent editing or deleting audit entries.
- **Atomic Batched Writes**: locking or unlocking updates `locks/{lockId}` and inserts an audit log in `locks/{lockId}/activities/{activityId}` in a single Firestore batch.
- **Seed Script** ([scripts/seed.mjs](scripts/seed.mjs)): idempotently seeds **8 smart padlocks across 6 hardware models** (including 3 padlocks under 20% battery: `14%`, `8%`, and `17%`), initial activity logs, and 1 test user (`test@example.com` / `password`). Supports `--reset` via `npm run seed:reset`.

### Web App (`web/`)
- Built with **Park UI** (`@ark-ui/react` + **Panda CSS**) and **Lucide** icons (`lucide-react`).
- Login page with email/password validation, friendly error mapping, and an emulator autofill helper.
- Real-time Lock List with search by **name, serial, site zone, or hardware model**, status filter segments, status badges, battery indicators (**red under 20%**), action cooldowns, Park UI toast notifications, and a low-battery warning banner.
- **Factory-New Auto-Pairing Radar (BLE / Matter)** & **Manual Add Lock** modal with inline validation errors and **6 smart padlock models** (`AirShackle UWB Pro`, `TapLock Bio Pro`, `CargoLock Fleet Pro`, `Helios Solar Padlock`, `Titan Boron Vault`, `LockCore Mini`) — pairing out-of-the-box products (`Unassigned` zone) with distinct model capabilities while keeping battery monitoring across all models.
- Lock Detail page with **model-adaptive padlock controls** (Auto-Relock timer, UWB proximity, Biometric Touch ID, Guest/Courier OTP PIN, NFC tap, Dual-Auth shield, Cargo shock sensor, Solar trickle boost, Tamper siren, Acoustic finder), **Device Configuration & OTA Firmware Update** (rename padlock, assign site zone, 4-stage OTA firmware flash with `≥20%` battery guard, hardware self-test, battery recharge simulation, unpair confirmation), Park UI **Toast notifications**, **action cooldowns**, and the **10 most recent activities** in real time.
- **Bonus**: real-time cross-client updates (`onSnapshot`) and persisted **Dark Mode** toggle.

### Mobile App (`mobile/`)
- Clean Android Material 3 interface using **Poppins** typography (`google_fonts`) and **Material Symbols** Android icons (`material_symbols_icons`).
- Docked Material 3 `NavigationBar` with 3 balanced tabs: **Padlocks** (compact responsive grid + fleet summary bar + zone/low-battery filters + quick atomic toggle), **Pair** (factory-new BLE/Matter/UWB padlock radar scanner + manual registration by model), and **Scenes** (one-tap automations: Site Lockdown, After-Hours Guard, Rotate Guest PINs).
- Lock Detail screen with radial battery/status dial, circular cooldown progress ring, **model-adaptive padlock controls**, **Device & Firmware settings** (rename & site zone sheet, 4-stage OTA firmware update sheet with `≥20%` battery guard, hardware self-test, battery recharge simulation, unpair padlock), and the **10 most recent activities**.
- Dedicated **Loading**, **Empty**, and **Error** (including offline / no internet + Retry) states across screens.
- **Bonus**: real-time updates (`.snapshots()`), Flutter Web preview support, and **Dark Mode** toggle.

---

## Project Structure

```text
Smart-Lock/
├── firebase.json              # Firebase Emulator Suite + Hosting config
├── .firebaserc                # Default local demo project (demo-smart-lock)
├── firestore.rules            # Firestore security rules
├── firestore.indexes.json     # Firestore index configuration
├── package.json               # Root scripts & Firebase tooling
├── scripts/
│   └── seed.mjs               # Seed / reset 8 smart padlocks + test@example.com / password
├── tests/
│   └── firestore.rules.test.mjs # Automated Firestore rules unit tests
├── web/                       # React + Vite + TypeScript + Park UI (Panda CSS) + Lucide + Firebase JS SDK
└── mobile/                    # Flutter + FlutterFire + Poppins + Material Symbols (Android Smart Home UI)
```

---

## How to Run Locally

### Prerequisites
- **Node.js** 20+ and **npm**
- **Java JDK 21** (required by the Firebase Firestore Emulator)
- **Flutter SDK** 3.x (with Android Emulator / iOS Simulator / physical device)

### 1. Install Dependencies
```bash
# Root Firebase tools + Web app dependencies
npm run install:all

# Flutter mobile app dependencies
cd mobile
flutter pub get
cd ..
```

### 2. Start the Firebase Emulator Suite
Open Terminal 1 in the repository root:
```bash
npm run emulators
```
This starts:
- **Auth Emulator**: `http://127.0.0.1:9099`
- **Firestore Emulator**: `http://127.0.0.1:8080`
- **Emulator UI**: `http://127.0.0.1:4000`

> Note: Emulators bind to `0.0.0.0` so Android Emulators (`10.0.2.2`) and devices on your local network can connect seamlessly.

### 3. Run the Seed Script
Open Terminal 2 in the repository root (while emulators are running):
```bash
# Seed or reset & re-seed with 8 varied smart locks across 6 hardware models
npm run seed:reset
```
This creates:
- User: `test@example.com` / `password`
- 8 smart padlocks across 6 padlock models (`AirShackle UWB Pro`, `TapLock Bio Pro`, `CargoLock Fleet Pro`, `Helios Solar Padlock`, `Titan Boron Vault`, `LockCore Mini`) — including 3 padlocks under 20% battery (`14%`, `8%`, `17%`).

### 4. Run the Web App
Open Terminal 3 in the repository root:
```bash
npm run dev:web
```
Open `http://localhost:5173` and sign in with `test@example.com` / `password`.

### 5. Run the Mobile App (Flutter)
Open Terminal 4:
```bash
cd mobile
flutter run
```
- **Android Emulator**: automatically connects to `10.0.2.2` for Auth (`9099`) and Firestore (`8080`).
- **iOS Simulator / Desktop / Web**: automatically connects to `127.0.0.1`.
- **Browser Preview (without Android Emulator)**:
  ```bash
  cd mobile
  flutter build web --pwa-strategy=none
  npx serve build/web -l 8085
  ```
  Then open `http://localhost:8085`.
- **Physical Device on LAN**: pass your computer's local IP:
  ```bash
  flutter run --dart-define=EMULATOR_HOST=192.168.1.50
  ```
- **Live Firebase Spark Project**: configure `web/.env.local` with `VITE_USE_EMULATOR=false` + your Firebase Web keys, run `flutterfire configure` inside `mobile/`, and run Flutter with `--dart-define=USE_EMULATOR=false`.

### 6. Run Tests & Verification
```bash
# Firestore security rules tests (runs automatically inside Firestore Emulator)
npm run test:rules

# Web production typecheck + build
npm run build:web

# Flutter static analysis & unit/widget tests
cd mobile
flutter analyze
flutter test
```

---

## Main Design Decisions

1. **Spark-Plan-Only Serverless Architecture**: Both clients talk directly to Firebase Auth and Cloud Firestore with zero backend server or Cloud Functions required, keeping hosting and usage within Firebase's free Spark tier.
2. **Atomic Batched Writes for State + Audit Consistency**: Every lock/unlock operation executes a single Firestore `writeBatch` (`lock` update + `activity` creation). This guarantees that a lock's status can never change without a corresponding activity log entry.
3. **Defense-in-Depth Validation & Extensible Security Rules**:
   - The web "Add Lock" form validates all fields inline before submission.
   - Firestore Security Rules independently enforce authentication, allowed `status` values, numeric `battery` range (`0–100`), `^LK[0-9]{6}$` serial formatting, and immutable `activities` with `by == request.auth.uid`.
   - Rules check required fields via `hasAll` rather than `hasOnly` so future features (e.g., lock location, notes, tags) can be added cleanly without breaking backward compatibility.
4. **Double-Click / Double-Tap Prevention**: Both Web and Mobile maintain per-lock in-flight tracking (`useRef` + React state on Web; `_togglingIds` / `_isToggling` state on Mobile) alongside disabled loading buttons, eliminating duplicate batched writes on rapid taps.
5. **Realtime Sync & Resilient Offline Handling**: Using Firestore snapshots (`onSnapshot` / `.snapshots()`) gives instant cross-device updates (lock on Web → Mobile updates immediately). On Mobile, `includeMetadataChanges: true` plus write timeouts and retryable error states ensure users get clear feedback when offline or unreachable.
6. **Zero-Friction Local Setup (`demo-smart-lock`)**: Using Firebase's `demo-` project ID convention lets the Emulator Suite, seed script, web app, and mobile app run immediately with no external cloud login required.

---

## What I Would Improve With More Time

- **Role-Based Access Control (RBAC) & Lock Ownership**: Add per-organization or per-user lock scoping and roles (Admin vs. Operator vs. Viewer) via custom claims or a `users/{uid}` profile document.
- **Unique Serial Enforcement**: Prevent duplicate serial numbers at the database level using a `serials/{serial}` reservation document written inside a Firestore transaction when creating a lock.
- **Actor Identity & Paginated Activity History**: Store or resolve user display names/emails alongside `uid`, and add cursor-based pagination (`startAfterDocument`) to inspect history beyond the latest 10 events.
- **Proactive Low-Battery Alerts**: Add battery trend tracking, push/local notifications when a lock drops under 20%, and dedicated filter chips (`All`, `Locked`, `Unlocked`, `Low Battery`).
- **Automated E2E & CI/CD Pipeline**: Add Playwright tests for Web, Flutter integration tests, and GitHub Actions workflows to run tests, deploy Web to Firebase Hosting, and attach signed release APKs to GitHub Releases.

---

## How AI Tools Were Used

An AI coding assistant (**Antigravity**) was used throughout the session to:
- Inspect the local environment (Node, Java, Flutter) and scaffold the monorepo layout (`firebase.json`, `web/`, and `mobile/`).
- Draft and verify Firestore Security Rules (`firestore.rules`) along with an automated `@firebase/rules-unit-testing` suite (`tests/firestore.rules.test.mjs`) to prove every rule constraint passes against the real emulator.
- Implement the React + Vite + Tailwind web application and Flutter + FlutterFire mobile application with real-time updates, batched writes, form validation, offline/error states, and dark mode.
- Run builds, static analysis (`tsc`, `vite build`, `flutter analyze`), and automated test suites to verify everything compiles and passes cleanly.
