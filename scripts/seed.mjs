import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

const PROJECT_ID = process.env.FIREBASE_PROJECT_ID || 'demo-smart-lock';
const USE_EMULATOR = process.env.USE_FIREBASE_EMULATOR !== 'false';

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
  displayName: 'Test Operator',
};

const now = Date.now();
const minutesAgo = (mins) => Timestamp.fromMillis(now - mins * 60 * 1000);

const SEED_LOCKS = [
  {
    id: 'lock-001',
    name: 'Warehouse Gate',
    serial: 'LK000123',
    status: 'locked',
    battery: 87,
    model: 'aegis-uwb',
    room: 'Main Entry',
    firmware: 'v4.2.1',
    signalStrength: -46,
    guestPin: '482910',
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      biometricEnabled: true,
      proximityUnlockEnabled: true,
      proximityRangeMeters: 2.5,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(15),
    activities: [
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(180) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(120) },
      { id: 'act-003', action: 'unlocked', createdAt: minutesAgo(45) },
      { id: 'act-004', action: 'locked', createdAt: minutesAgo(15) },
    ],
  },
  {
    id: 'lock-002',
    name: 'Server Room Door',
    serial: 'LK000245',
    status: 'locked',
    battery: 14,
    model: 'titan-vault',
    room: 'Data Center',
    firmware: 'v3.9.0',
    signalStrength: -54,
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 15,
      dualAuthEnabled: true,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(40),
    activities: [
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(95) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(40) },
    ],
  },
  {
    id: 'lock-003',
    name: 'Loading Bay B',
    serial: 'LK000389',
    status: 'unlocked',
    battery: 62,
    model: 'sentinel-bio',
    room: 'Logistics Zone',
    firmware: 'v3.4.2',
    signalStrength: -61,
    guestPin: '739204',
    features: {
      autoLockEnabled: false,
      autoLockSeconds: 60,
      biometricEnabled: true,
      tamperAlarmEnabled: true,
    },
    updatedAt: minutesAgo(8),
    activities: [
      { id: 'act-001', action: 'locked', createdAt: minutesAgo(240) },
      { id: 'act-002', action: 'unlocked', createdAt: minutesAgo(8) },
    ],
  },
  {
    id: 'lock-004',
    name: 'Storage Cage North',
    serial: 'LK000412',
    status: 'locked',
    battery: 9,
    model: 'core-mini',
    room: 'Storage',
    firmware: 'v2.1.4',
    signalStrength: -72,
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
    },
    updatedAt: minutesAgo(130),
    activities: [
      { id: 'act-001', action: 'unlocked', createdAt: minutesAgo(300) },
      { id: 'act-002', action: 'locked', createdAt: minutesAgo(130) },
    ],
  },
  {
    id: 'lock-005',
    name: 'Roof Access Hatch',
    serial: 'LK000501',
    status: 'unlocked',
    battery: 95,
    model: 'sentinel-bio',
    room: 'Rooftop',
    firmware: 'v3.4.2',
    signalStrength: -58,
    guestPin: '195047',
    features: {
      autoLockEnabled: true,
      autoLockSeconds: 45,
      biometricEnabled: true,
      tamperAlarmEnabled: false,
    },
    updatedAt: minutesAgo(5),
    activities: [
      { id: 'act-001', action: 'locked', createdAt: minutesAgo(600) },
      { id: 'act-002', action: 'unlocked', createdAt: minutesAgo(5) },
    ],
  },
];

async function ensureSeedUser() {
  try {
    const existing = await auth.getUserByEmail(SEED_USER.email);
    await auth.updateUser(existing.uid, {
      password: SEED_USER.password,
      displayName: SEED_USER.displayName,
    });
    console.log(`Updated existing user: ${SEED_USER.email} (uid: ${existing.uid})`);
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
      room: lock.room,
      firmware: lock.firmware,
      signalStrength: lock.signalStrength,
      features: lock.features,
      updatedAt: lock.updatedAt,
    };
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
  console.log(`Seeded ${SEED_LOCKS.length} smart locks across 4 hardware models and their initial activity logs.`);
}

async function main() {
  console.log(`Seeding project "${PROJECT_ID}"...`);
  if (USE_EMULATOR) {
    console.log(
      `Using emulators -> Auth: ${process.env.FIREBASE_AUTH_EMULATOR_HOST}, Firestore: ${process.env.FIRESTORE_EMULATOR_HOST}`,
    );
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
