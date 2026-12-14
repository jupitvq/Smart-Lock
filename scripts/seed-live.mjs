import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { initializeApp } from 'firebase/app';
import {
  createUserWithEmailAndPassword,
  getAuth,
  signInWithEmailAndPassword,
  updateProfile,
} from 'firebase/auth';
import {
  Timestamp,
  collection,
  doc,
  getDocs,
  getFirestore,
  writeBatch,
} from 'firebase/firestore';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..');

function loadEnvFile(filePath) {
  if (!fs.existsSync(filePath)) return {};
  const vars = {};
  const lines = fs.readFileSync(filePath, 'utf8').split(/\r?\n/);
  for (const line of lines) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq === -1) continue;
    const key = trimmed.slice(0, eq).trim();
    const val = trimmed.slice(eq + 1).trim().replace(/^["']|["']$/g, '');
    vars[key] = val;
  }
  return vars;
}

const fileEnv = {
  ...loadEnvFile(path.join(ROOT, 'web', '.env.production')),
  ...loadEnvFile(path.join(ROOT, 'web', '.env.production.local')),
};

const env = (key) => process.env[key] || fileEnv[key] || '';

const firebaseConfig = {
  apiKey: env('VITE_FIREBASE_API_KEY'),
  authDomain: env('VITE_FIREBASE_AUTH_DOMAIN'),
  projectId: env('VITE_FIREBASE_PROJECT_ID'),
  storageBucket: env('VITE_FIREBASE_STORAGE_BUCKET'),
  messagingSenderId: env('VITE_FIREBASE_MESSAGING_SENDER_ID'),
  appId: env('VITE_FIREBASE_APP_ID'),
};

if (!firebaseConfig.projectId || firebaseConfig.projectId.startsWith('demo-')) {
  console.error(
    'Missing live Firebase config in web/.env.production.local (found projectId: ' +
      (firebaseConfig.projectId || 'empty') +
      ').',
  );
  process.exit(1);
}

const SEED_USER = {
  email: 'test@example.com',
  password: 'password',
  displayName: 'Alex Operator',
};

const now = Date.now();
const minutesAgo = (mins) => Timestamp.fromMillis(now - mins * 60 * 1000);
const daysAgo = (days, extraMins = 0) =>
  Timestamp.fromMillis(now - (days * 24 * 60 + extraMins) * 60 * 1000);

const SEED_LOCKS = [
  {
    id: 'lock-001',
    name: 'Warehouse Main Gate',
    serial: 'LK000101',
    status: 'locked',
    battery: 92,
    model: 'uwb-shackle',
    zone: 'Warehouse',
    firmware: 'v4.3.0',
    signalStrength: -36,
    guestPin: '482910',
    sharedUsers: [
      {
        id: 'share-001',
        name: 'Dina Pratama',
        email: 'dina.ops@company.com',
        role: 'operator',
        expiresLabel: 'Permanent',
        grantedAt: '2026-12-10T08:00:00.000Z',
      },
    ],
    automations: [
      {
        id: 'auto-001',
        name: 'Night Lockout Guard',
        kind: 'conditional',
        enabled: true,
        days: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        timeMode: 'time_window',
        startTime: '22:00',
        endTime: '06:00',
        condition: 'is_unlocked',
        action: 'lock',
        triggerCount: 4,
        lastTriggeredAt: new Date(now - 14 * 60 * 60 * 1000).toISOString(),
        createdAt: '2026-12-01T08:00:00.000Z',
      },
      {
        id: 'auto-002',
        name: 'Morning Shift Auto-Unlock',
        kind: 'schedule',
        enabled: true,
        days: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
        timeMode: 'at_time',
        startTime: '07:30',
        condition: 'always',
        action: 'unlock',
        triggerCount: 9,
        lastTriggeredAt: new Date(now - 9 * 60 * 60 * 1000).toISOString(),
        createdAt: '2026-12-01T08:05:00.000Z',
      },
    ],
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      biometricEnabled: true,
      proximityUnlockEnabled: true,
      proximityRangeMeters: 2.5,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(6),
    activities: [
      {
        id: 'act-001',
        action: 'unlocked',
        createdAt: daysAgo(5, 180),
        method: 'schedule',
        source: 'automation',
        actorName: 'Morning Shift Auto-Unlock',
        ruleName: 'Morning Shift Auto-Unlock',
        note: 'EVERY at 07:30 (Weekdays) → Auto-Unlock Padlock',
        batteryAtTime: 96,
        signalAtTime: -38,
      },
      {
        id: 'act-002',
        action: 'locked',
        createdAt: daysAgo(3, 60),
        method: 'automation',
        source: 'automation',
        actorName: 'Night Lockout Guard',
        ruleName: 'Night Lockout Guard',
        note: 'IF Padlock is unlocked WHEN 22:00–06:00 (Daily) → Auto-Lock Padlock',
        batteryAtTime: 95,
        signalAtTime: -37,
      },
      {
        id: 'act-003',
        action: 'unlocked',
        createdAt: daysAgo(2, 120),
        method: 'uwb',
        source: 'padlock',
        actorName: 'Dina Pratama',
        note: 'UWB hands-free approach detected (1.8m range)',
        batteryAtTime: 94,
        signalAtTime: -35,
      },
      {
        id: 'act-004',
        action: 'locked',
        createdAt: daysAgo(1, 210),
        method: 'biometric',
        source: 'padlock',
        actorName: 'Dina Pratama',
        note: 'Shackle latched & verified via 3D Touch ID',
        batteryAtTime: 93,
        signalAtTime: -36,
      },
      {
        id: 'act-005',
        action: 'unlocked',
        createdAt: minutesAgo(55),
        method: 'nfc',
        source: 'padlock',
        actorName: 'Alex Operator',
        note: 'Unlocked using ISO 14443-A staff NFC badge',
        batteryAtTime: 92,
        signalAtTime: -37,
      },
      {
        id: 'act-006',
        action: 'locked',
        createdAt: minutesAgo(6),
        method: 'manual',
        source: 'web',
        actorName: 'Alex Operator',
        note: 'Manual lock command from Web Console',
        batteryAtTime: 92,
        signalAtTime: -36,
      },
    ],
  },
  {
    id: 'lock-002',
    name: 'Cargo Container #04',
    serial: 'LK000208',
    status: 'locked',
    battery: 78,
    model: 'cargo-scan',
    zone: 'Loading Dock',
    firmware: 'v3.6.0',
    signalStrength: -52,
    online: true,
    failedAttempts: 3,
    tamperAlert: false,
    guestPin: '619402',
    sharedUsers: [
      {
        id: 'share-002',
        name: 'Budi Courier',
        email: 'budi.fleet@logistics.io',
        role: 'guest',
        expiresLabel: '24 hours',
        grantedAt: '2026-12-14T10:30:00.000Z',
      },
    ],
    automations: [
      {
        id: 'auto-003',
        name: 'After-Hours Wrong PIN Defense',
        kind: 'conditional',
        enabled: true,
        days: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        timeMode: 'time_window',
        startTime: '20:00',
        endTime: '06:00',
        condition: 'wrong_pin',
        action: 'arm_tamper',
        triggerCount: 1,
        createdAt: '2026-12-03T11:00:00.000Z',
      },
    ],
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
      dropSensorEnabled: true,
    },
    updatedAt: minutesAgo(18),
    activities: [
      {
        id: 'act-001',
        action: 'unlocked',
        createdAt: daysAgo(4, 90),
        method: 'pin',
        source: 'padlock',
        actorName: 'Budi Courier',
        note: 'One-time freight OTP PIN accepted at Loading Dock',
        batteryAtTime: 82,
        signalAtTime: -50,
      },
      {
        id: 'act-002',
        action: 'locked',
        createdAt: daysAgo(2, 45),
        method: 'automation',
        source: 'automation',
        actorName: 'Auto-Lock Timer',
        note: 'Auto-relocked after 30s shackle inactivity',
        batteryAtTime: 80,
        signalAtTime: -51,
      },
      {
        id: 'act-003',
        action: 'unlocked',
        createdAt: daysAgo(1, 140),
        method: 'nfc',
        source: 'padlock',
        actorName: 'Budi Courier',
        note: 'Courier NFC manifest badge scan verified',
        batteryAtTime: 79,
        signalAtTime: -53,
      },
      {
        id: 'act-004',
        action: 'locked',
        createdAt: minutesAgo(18),
        method: 'manual',
        source: 'mobile',
        actorName: 'Alex Operator',
        note: 'Locked remotely from Mobile App over LTE-M',
        batteryAtTime: 78,
        signalAtTime: -52,
      },
    ],
  },
  {
    id: 'lock-003',
    name: 'Server Cage Rack B',
    serial: 'LK000314',
    status: 'locked',
    battery: 14,
    model: 'titan-vault',
    zone: 'Data Center',
    firmware: 'v3.9.0',
    signalStrength: -45,
    online: true,
    failedAttempts: 2,
    tamperAlert: false,
    sharedUsers: [
      {
        id: 'share-003',
        name: 'Raka Security Lead',
        email: 'raka.sec@company.com',
        role: 'admin',
        expiresLabel: 'Permanent',
        grantedAt: '2026-12-01T09:15:00.000Z',
      },
    ],
    automations: [
      {
        id: 'auto-004',
        name: 'Low Battery Fail-Safe Lock',
        kind: 'conditional',
        enabled: true,
        days: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        timeMode: 'anytime',
        startTime: '00:00',
        condition: 'battery_low',
        action: 'lock',
        triggerCount: 2,
        createdAt: '2026-12-02T09:00:00.000Z',
      },
    ],
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 15,
      dualAuthEnabled: true,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(42),
    activities: [
      {
        id: 'act-001',
        action: 'unlocked',
        createdAt: daysAgo(3, 120),
        method: 'nfc',
        source: 'padlock',
        actorName: 'Raka Security Lead',
        note: 'Dual-auth verified (NFC badge + app approval)',
        batteryAtTime: 18,
        signalAtTime: -44,
      },
      {
        id: 'act-002',
        action: 'locked',
        createdAt: daysAgo(1, 90),
        method: 'manual',
        source: 'web',
        actorName: 'Raka Security Lead',
        note: 'Secured after Data Center rack maintenance',
        batteryAtTime: 16,
        signalAtTime: -45,
      },
      {
        id: 'act-003',
        action: 'unlocked',
        createdAt: minutesAgo(110),
        method: 'manual',
        source: 'mobile',
        actorName: 'Alex Operator',
        note: 'Remote unlock for server fiber swap',
        batteryAtTime: 15,
        signalAtTime: -46,
      },
      {
        id: 'act-004',
        action: 'locked',
        createdAt: minutesAgo(42),
        method: 'automation',
        source: 'automation',
        actorName: 'Low Battery Fail-Safe Lock',
        ruleName: 'Low Battery Fail-Safe Lock',
        note: 'IF Battery drops below 20% WHEN Anytime → Auto-Lock Padlock',
        batteryAtTime: 14,
        signalAtTime: -45,
      },
    ],
  },
  {
    id: 'lock-004',
    name: 'Loading Bay Shutter',
    serial: 'LK000422',
    status: 'unlocked',
    battery: 64,
    model: 'bio-padlock',
    zone: 'Logistics',
    firmware: 'v3.5.0',
    signalStrength: -61,
    guestPin: '739204',
    automations: [
      {
        id: 'auto-005',
        name: 'Closing Time Auto-Lock',
        kind: 'schedule',
        enabled: true,
        days: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
        timeMode: 'at_time',
        startTime: '18:30',
        condition: 'always',
        action: 'lock',
        triggerCount: 6,
        createdAt: '2026-12-04T10:00:00.000Z',
      },
      {
        id: 'auto-006',
        name: 'After-Hours Open Shackle Lock',
        kind: 'conditional',
        enabled: true,
        days: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        timeMode: 'time_window',
        startTime: '21:00',
        endTime: '06:00',
        condition: 'is_unlocked',
        action: 'lock',
        triggerCount: 3,
        createdAt: '2026-12-05T10:00:00.000Z',
      },
    ],
    features: {
      autoLockEnabled: false,
      autoLockSeconds: 60,
      biometricEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(9),
    activities: [
      {
        id: 'act-001',
        action: 'locked',
        createdAt: daysAgo(4, 150),
        method: 'schedule',
        source: 'automation',
        actorName: 'Closing Time Auto-Lock',
        ruleName: 'Closing Time Auto-Lock',
        note: 'EVERY at 18:30 (Weekdays) → Auto-Lock Padlock',
        batteryAtTime: 68,
        signalAtTime: -60,
      },
      {
        id: 'act-002',
        action: 'unlocked',
        createdAt: daysAgo(2, 85),
        method: 'biometric',
        source: 'padlock',
        actorName: 'Alex Operator',
        note: 'Fingerprint sensor unlock on Loading Bay Shutter',
        batteryAtTime: 66,
        signalAtTime: -61,
      },
      {
        id: 'act-003',
        action: 'locked',
        createdAt: daysAgo(1, 45),
        method: 'manual',
        source: 'web',
        actorName: 'Alex Operator',
        note: 'Secured between freight deliveries',
        batteryAtTime: 65,
        signalAtTime: -60,
      },
      {
        id: 'act-004',
        action: 'unlocked',
        createdAt: minutesAgo(9),
        method: 'pin',
        source: 'padlock',
        actorName: 'Dock Crew PIN',
        note: 'Temporary guest PIN verified for unloading',
        batteryAtTime: 64,
        signalAtTime: -61,
      },
    ],
  },
  {
    id: 'lock-005',
    name: 'West Perimeter Gate',
    serial: 'LK000535',
    status: 'locked',
    battery: 99,
    model: 'solar-padlock',
    zone: 'Perimeter',
    firmware: 'v2.9.2',
    signalStrength: -74,
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 45,
      solarBoostEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(27),
    activities: [
      {
        id: 'act-001',
        action: 'unlocked',
        createdAt: daysAgo(1, 195),
        method: 'manual',
        source: 'mobile',
        actorName: 'Alex Operator',
        note: 'Perimeter patrol gate check via Mobile App',
        batteryAtTime: 98,
        signalAtTime: -73,
      },
      {
        id: 'act-002',
        action: 'locked',
        createdAt: minutesAgo(27),
        method: 'manual',
        source: 'mobile',
        actorName: 'Alex Operator',
        note: 'Gate re-secured · Solar MPPT charging at 99%',
        batteryAtTime: 99,
        signalAtTime: -74,
      },
    ],
  },
  {
    id: 'lock-006',
    name: 'Tool Storage Cage',
    serial: 'LK000649',
    status: 'locked',
    battery: 8,
    model: 'core-mini',
    zone: 'Workshop',
    firmware: 'v2.1.4',
    signalStrength: -83,
    online: false,
    failedAttempts: 0,
    tamperAlert: false,
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
    },
    updatedAt: minutesAgo(135),
    activities: [
      {
        id: 'act-001',
        action: 'unlocked',
        createdAt: daysAgo(2, 60),
        method: 'manual',
        source: 'mobile',
        actorName: 'Alex Operator',
        note: 'Tool checkout at Workshop bay',
        batteryAtTime: 11,
        signalAtTime: -81,
      },
      {
        id: 'act-002',
        action: 'locked',
        createdAt: minutesAgo(135),
        method: 'manual',
        source: 'web',
        actorName: 'Alex Operator',
        note: 'Last lock recorded before BLE heartbeat dropped',
        batteryAtTime: 8,
        signalAtTime: -83,
      },
    ],
  },
  {
    id: 'lock-007',
    name: 'Equipment Yard Fence',
    serial: 'LK000756',
    status: 'unlocked',
    battery: 83,
    model: 'uwb-shackle',
    zone: 'Yard',
    firmware: 'v4.2.1',
    signalStrength: -68,
    guestPin: '305821',
    automations: [
      {
        id: 'auto-007',
        name: 'Night Yard Lockdown',
        kind: 'conditional',
        enabled: true,
        days: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        timeMode: 'time_window',
        startTime: '21:30',
        endTime: '06:00',
        condition: 'is_unlocked',
        action: 'lock',
        triggerCount: 2,
        createdAt: '2026-12-06T12:00:00.000Z',
      },
    ],
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      biometricEnabled: true,
      proximityUnlockEnabled: true,
      proximityRangeMeters: 3.0,
      nfcEnabled: true,
      tamperAlarmEnabled: false,
    },
    updatedAt: minutesAgo(4),
    activities: [
      {
        id: 'act-001',
        action: 'unlocked',
        createdAt: daysAgo(5, 60),
        method: 'nfc',
        source: 'padlock',
        actorName: 'Dina Pratama',
        note: 'Equipment Yard gate unlocked for forklift entry',
        batteryAtTime: 89,
        signalAtTime: -66,
      },
      {
        id: 'act-002',
        action: 'locked',
        createdAt: daysAgo(3, 180),
        method: 'schedule',
        source: 'automation',
        actorName: 'Night Yard Lockdown',
        ruleName: 'Night Yard Lockdown',
        note: 'IF Padlock is unlocked WHEN 21:30–06:00 (Daily) → Auto-Lock Padlock',
        batteryAtTime: 87,
        signalAtTime: -67,
      },
      {
        id: 'act-003',
        action: 'unlocked',
        createdAt: daysAgo(1, 210),
        method: 'manual',
        source: 'mobile',
        actorName: 'Alex Operator',
        note: 'Morning inspection unlock via Mobile App',
        batteryAtTime: 86,
        signalAtTime: -68,
      },
      {
        id: 'act-004',
        action: 'locked',
        createdAt: minutesAgo(180),
        method: 'schedule',
        source: 'automation',
        actorName: 'Night Yard Lockdown',
        ruleName: 'Night Yard Lockdown',
        note: 'Yard fence secured automatically after shift',
        batteryAtTime: 85,
        signalAtTime: -67,
      },
      {
        id: 'act-005',
        action: 'unlocked',
        createdAt: minutesAgo(4),
        method: 'uwb',
        source: 'padlock',
        actorName: 'Alex Operator',
        note: 'Hands-free UWB unlock on Equipment Yard approach',
        batteryAtTime: 83,
        signalAtTime: -68,
      },
    ],
  },
  {
    id: 'lock-008',
    name: 'Roof Generator Hatch',
    serial: 'LK000864',
    status: 'locked',
    battery: 17,
    model: 'solar-padlock',
    zone: 'Rooftop',
    firmware: 'v2.8.0',
    signalStrength: -79,
    online: true,
    failedAttempts: 0,
    tamperAlert: true,
    tamperReason: 'Shackle vibration detected (3.8G)',
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 60,
      solarBoostEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(75),
    activities: [
      {
        id: 'act-001',
        action: 'unlocked',
        createdAt: daysAgo(2, 120),
        method: 'manual',
        source: 'mobile',
        actorName: 'Alex Operator',
        note: 'Rooftop generator inspection access',
        batteryAtTime: 19,
        signalAtTime: -77,
      },
      {
        id: 'act-002',
        action: 'locked',
        createdAt: minutesAgo(75),
        method: 'manual',
        source: 'web',
        actorName: 'Alex Operator',
        note: 'Re-locked prior to 3.8G shackle vibration event',
        batteryAtTime: 17,
        signalAtTime: -79,
      },
    ],
  },
];

async function main() {
  console.log(`Seeding live Firebase project "${firebaseConfig.projectId}"...`);
  const app = initializeApp(firebaseConfig);
  const auth = getAuth(app);
  const db = getFirestore(app);

  let userCred;
  try {
    userCred = await signInWithEmailAndPassword(
      auth,
      SEED_USER.email,
      SEED_USER.password,
    );
    console.log(`Signed in existing user: ${SEED_USER.email} (${userCred.user.uid})`);
  } catch (err) {
    if (
      err?.code === 'auth/user-not-found' ||
      err?.code === 'auth/invalid-credential'
    ) {
      userCred = await createUserWithEmailAndPassword(
        auth,
        SEED_USER.email,
        SEED_USER.password,
      );
      await updateProfile(userCred.user, {
        displayName: SEED_USER.displayName,
      });
      console.log(`Created user: ${SEED_USER.email} (${userCred.user.uid})`);
    } else {
      throw err;
    }
  }

  const uid = userCred.user.uid;
  const existingLocks = await getDocs(collection(db, 'locks'));
  const existingIds = new Set(existingLocks.docs.map((d) => d.id));

  const batch = writeBatch(db);
  for (const lock of SEED_LOCKS) {
    const lockRef = doc(db, 'locks', lock.id);
    const lockDoc = {
      name: lock.name,
      serial: lock.serial,
      status: lock.status,
      battery: lock.battery,
      model: lock.model,
      zone: lock.zone,
      firmware: lock.firmware,
      signalStrength: lock.signalStrength,
      online: lock.online ?? true,
      failedAttempts: lock.failedAttempts ?? 0,
      tamperAlert: lock.tamperAlert ?? false,
      sharedUsers: lock.sharedUsers ?? [],
      automations: lock.automations ?? [],
      features: lock.features,
      updatedAt: lock.updatedAt,
    };
    if (lock.tamperReason) lockDoc.tamperReason = lock.tamperReason;
    if (lock.guestPin) lockDoc.guestPin = lock.guestPin;
    batch.set(lockRef, lockDoc);

    // Activities are immutable in firestore.rules (allow update: if false),
    // so only create seeded activities if this lock wasn't already seeded.
    if (!existingIds.has(lock.id)) {
      for (const activity of lock.activities) {
        const actRef = doc(db, 'locks', lock.id, 'activities', activity.id);
        const actDoc = {
          action: activity.action,
          by: uid,
          createdAt: activity.createdAt,
          method: activity.method ?? 'manual',
          source: activity.source ?? 'web',
        };
        if (activity.actorName) actDoc.actorName = activity.actorName;
        if (activity.note) actDoc.note = activity.note;
        if (typeof activity.batteryAtTime === 'number') {
          actDoc.batteryAtTime = activity.batteryAtTime;
        }
        if (typeof activity.signalAtTime === 'number') {
          actDoc.signalAtTime = activity.signalAtTime;
        }
        if (activity.ruleName) actDoc.ruleName = activity.ruleName;
        batch.set(actRef, actDoc);
      }
    }
  }

  await batch.commit();
  console.log(
    `Seeded ${SEED_LOCKS.length} smart padlocks into live project "${firebaseConfig.projectId}"!`,
  );
  console.log(`Login credentials: ${SEED_USER.email} / ${SEED_USER.password}`);
  process.exit(0);
}

main().catch((err) => {
  console.error('Live seed failed:', err);
  process.exit(1);
});
