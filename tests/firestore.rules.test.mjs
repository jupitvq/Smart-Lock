import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
  deleteDoc,
} from 'firebase/firestore';

const PROJECT_ID = 'demo-smart-lock';

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: readFileSync('firestore.rules', 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  await testEnv.cleanup();
});

const validLock = (overrides = {}) => ({
  name: 'Warehouse Gate',
  serial: 'LK000123',
  status: 'locked',
  battery: 85,
  updatedAt: serverTimestamp(),
  ...overrides,
});

describe('Firestore Security Rules — Lock Manager', () => {
  it('blocks unauthenticated read and write access', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'locks/lock-1'), validLock());
    });

    const unauthDb = testEnv.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(unauthDb, 'locks/lock-1')));
    await assertFails(setDoc(doc(unauthDb, 'locks/lock-2'), validLock()));
    await assertFails(
      setDoc(doc(unauthDb, 'locks/lock-1/activities/act-1'), {
        action: 'locked',
        by: 'anon',
        createdAt: serverTimestamp(),
      }),
    );
  });

  it('allows authenticated users to create and read a valid lock', async () => {
    const authDb = testEnv.authenticatedContext('user-1').firestore();
    await assertSucceeds(setDoc(doc(authDb, 'locks/lock-1'), validLock()));
    await assertSucceeds(getDoc(doc(authDb, 'locks/lock-1')));
  });

  it('validates status is strictly locked or unlocked', async () => {
    const authDb = testEnv.authenticatedContext('user-1').firestore();
    await assertSucceeds(setDoc(doc(authDb, 'locks/lock-ok-1'), validLock({ status: 'locked' })));
    await assertSucceeds(setDoc(doc(authDb, 'locks/lock-ok-2'), validLock({ status: 'unlocked' })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-bad-1'), validLock({ status: 'open' })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-bad-2'), validLock({ status: 'LOCKED' })));
  });

  it('validates battery is between 0 and 100 inclusive', async () => {
    const authDb = testEnv.authenticatedContext('user-1').firestore();
    await assertSucceeds(setDoc(doc(authDb, 'locks/lock-0'), validLock({ battery: 0 })));
    await assertSucceeds(setDoc(doc(authDb, 'locks/lock-100'), validLock({ battery: 100 })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-neg'), validLock({ battery: -1 })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-high'), validLock({ battery: 101 })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-str'), validLock({ battery: '50' })));
  });

  it('validates serial matches LK + 6 digits', async () => {
    const authDb = testEnv.authenticatedContext('user-1').firestore();
    await assertSucceeds(setDoc(doc(authDb, 'locks/lock-s1'), validLock({ serial: 'LK000000' })));
    await assertSucceeds(setDoc(doc(authDb, 'locks/lock-s2'), validLock({ serial: 'LK987654' })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-b1'), validLock({ serial: 'LK12345' })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-b2'), validLock({ serial: 'LK1234567' })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-b3'), validLock({ serial: 'lk000123' })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-b4'), validLock({ serial: 'AB000123' })));
    await assertFails(setDoc(doc(authDb, 'locks/lock-b5'), validLock({ serial: 'LK00012A' })));
  });

  it('allows batched lock/unlock write + activity creation and blocks forged/mutated activities', async () => {
    const authDb = testEnv.authenticatedContext('user-1').firestore();
    const lockRef = doc(authDb, 'locks/lock-1');
    await assertSucceeds(setDoc(lockRef, validLock()));

    const batch = writeBatch(authDb);
    batch.update(lockRef, {
      status: 'unlocked',
      updatedAt: serverTimestamp(),
    });
    batch.set(doc(authDb, 'locks/lock-1/activities/act-1'), {
      action: 'unlocked',
      by: 'user-1',
      createdAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());

    // Forged uid must fail
    await assertFails(
      setDoc(doc(authDb, 'locks/lock-1/activities/act-forged'), {
        action: 'locked',
        by: 'other-user',
        createdAt: serverTimestamp(),
      }),
    );

    // Mutating or deleting existing audit activity must fail
    await assertFails(
      updateDoc(doc(authDb, 'locks/lock-1/activities/act-1'), { action: 'locked' }),
    );
    await assertFails(deleteDoc(doc(authDb, 'locks/lock-1/activities/act-1')));
  });
});
