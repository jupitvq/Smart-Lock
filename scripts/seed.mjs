import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

const PROJECT_ID = process.env.FIREBASE_PROJECT_ID || 'demo-smart-lock';
const USE_EMULATOR = process.env.USE_FIREBASE_EMULATOR !== 'false';
const SHOULD_RESET =
  process.argv.includes('--reset') || process.env.SEED_RESET === 'true';

if (USE_EMULATOR) {
  process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
  process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8080';
}

initializeApp({ projectId: PROJECT_ID });

const auth = getAuth();
const db = getFirestore();

const SEED_USER = {
  email: 'test@example.com',
  password: 'password',
  displayName: 'Alex Operator',
};

const now = Date.now();
const minutesAgo = (mins) => Timestamp.fromMillis(now - mins * 60 * 1000);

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
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(260) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(210) },
      { id: 'act-003', action: 'unlocked', createdAt: minutesAgo(55) },
      { id: 'act-004', action: 'locked', createdAt: minutesAgo(6) },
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
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
      dropSensorEnabled: true,
    },
    updatedAt: minutesAgo(18),
    activities: [
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(140) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(18) },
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
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 15,
      dualAuthEnabled: true,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(42),
    activities: [
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(110) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(42) },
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
    features: {
      autoLockEnabled: false,
      autoLockSeconds: 60,
      biometricEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(9),
    activities: [
      { id: 'act-001', action: 'locked', createdAt: minutesAgo(310) },
      { id: 'act-002', action: 'unlocked', createdAt: minutesAgo(9) },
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
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(195) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(27) },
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
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(420) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(135) },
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
      { id: 'act-001', action: 'locked', createdAt: minutesAgo(180) },
      { id: 'act-002', action: 'unlocked', createdAt: minutesAgo(4) },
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
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(290) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(75) },
    ],
  },
];

async function clearAllLocks() {
  const snapshot = await db.collection('locks').get();
  if (snapshot.empty) {
    console.log('No existing locks found to clear.');
    return;
  }

  let deletedLocks = 0;
  let deletedActivities = 0;

  for (const lockDoc of snapshot.docs) {
    const actsSnap = await lockDoc.ref.collection('activities').get();
    const batch = db.batch();
    for (const actDoc of actsSnap.docs) {
      batch.delete(actDoc.ref);
      deletedActivities += 1;
    }
    batch.delete(lockDoc.ref);
    await batch.commit();
    deletedLocks += 1;
  }

  console.log(
    `Reset Firestore: deleted ${deletedLocks} padlocks and ${deletedActivities} activities.`,
  );
}

async function ensureSeedUser() {
  try {
    const existing = await auth.getUserByEmail(SEED_USER.email);
    await auth.updateUser(existing.uid, {
      password: SEED_USER.password,
      displayName: SEED_USER.displayName,
    });
    console.log(
      `Updated existing user: ${SEED_USER.email} (uid: ${existing.uid})`,
    );
    return existing;
  } catch (err) {
    if (err?.code === 'auth/user-not-found') {
      const created = await auth.createUser(SEED_USER);
      console.log(`Created user: ${SEED_USER.email} (uid: ${created.uid})`);
      return created;
    }
    throw err;
  }
}

async function seedLocks(uid) {
  const batch = db.batch();

  for (const lock of SEED_LOCKS) {
    const lockRef = db.collection('locks').doc(lock.id);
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
      features: lock.features,
      updatedAt: lock.updatedAt,
    };
    if (lock.tamperReason) {
      lockDoc.tamperReason = lock.tamperReason;
    }
    if (lock.guestPin) {
      lockDoc.guestPin = lock.guestPin;
    }
    batch.set(lockRef, lockDoc);

    for (const activity of lock.activities) {
      const activityRef = lockRef.collection('activities').doc(activity.id);
      batch.set(activityRef, {
        action: activity.action,
        by: uid,
        createdAt: activity.createdAt,
      });
    }
  }

  await batch.commit();
  console.log(
    `Seeded ${SEED_LOCKS.length} smart padlocks across 6 padlock models (3 under 20% battery).`,
  );
}

async function main() {
  console.log(
    `Seeding project "${PROJECT_ID}"${SHOULD_RESET ? ' (RESET MODE)' : ''}...`,
  );
  if (USE_EMULATOR) {
    console.log(
      `Using emulators -> Auth: ${process.env.FIREBASE_AUTH_EMULATOR_HOST}, Firestore: ${process.env.FIRESTORE_EMULATOR_HOST}`,
    );
  }

  if (SHOULD_RESET) {
    await clearAllLocks();
  }

  const user = await ensureSeedUser();
  await seedLocks(user.uid);

  console.log('\nSeed completed successfully!');
  console.log(`Login credentials: ${SEED_USER.email} / ${SEED_USER.password}`);
  process.exit(0);
}

main().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
