import {
  addDoc,
  collection,
  doc,
  limit,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  writeBatch,
  type Unsubscribe,
} from 'firebase/firestore';
import { db } from '../lib/firebase';
import type {
  ActivityFirestoreData,
  LockActivity,
  LockFirestoreData,
  LockStatus,
  NewLockInput,
  SmartLock,
} from '../types/lock';

const LOCKS_COLLECTION = 'locks';
const ACTIVITIES_SUBCOLLECTION = 'activities';

function mapLock(id: string, data: LockFirestoreData): SmartLock {
  return {
    id,
    name: data.name,
    serial: data.serial,
    status: data.status,
    battery: data.battery,
    updatedAt: data.updatedAt ? data.updatedAt.toDate() : null,
  };
}

function mapActivity(id: string, data: ActivityFirestoreData): LockActivity {
  return {
    id,
    action: data.action,
    by: data.by,
    createdAt: data.createdAt ? data.createdAt.toDate() : null,
  };
}

export function subscribeToLocks(
  onData: (locks: SmartLock[]) => void,
  onError: (error: Error) => void,
): Unsubscribe {
  const q = query(collection(db, LOCKS_COLLECTION), orderBy('name', 'asc'));
  return onSnapshot(
    q,
    (snapshot) => {
      const locks = snapshot.docs.map((d) =>
        mapLock(d.id, d.data() as LockFirestoreData),
      );
      onData(locks);
    },
    (error) => onError(error),
  );
}

export function subscribeToLock(
  lockId: string,
  onData: (lock: SmartLock | null) => void,
  onError: (error: Error) => void,
): Unsubscribe {
  const lockRef = doc(db, LOCKS_COLLECTION, lockId);
  return onSnapshot(
    lockRef,
    (snapshot) => {
      if (!snapshot.exists()) {
        onData(null);
        return;
      }
      onData(mapLock(snapshot.id, snapshot.data() as LockFirestoreData));
    },
    (error) => onError(error),
  );
}

export function subscribeToLockActivities(
  lockId: string,
  maxItems: number,
  onData: (activities: LockActivity[]) => void,
  onError: (error: Error) => void,
): Unsubscribe {
  const activitiesRef = collection(
    db,
    LOCKS_COLLECTION,
    lockId,
    ACTIVITIES_SUBCOLLECTION,
  );
  const q = query(
    activitiesRef,
    orderBy('createdAt', 'desc'),
    limit(maxItems),
  );

  return onSnapshot(
    q,
    (snapshot) => {
      const activities = snapshot.docs.map((d) =>
        mapActivity(d.id, d.data() as ActivityFirestoreData),
      );
      onData(activities);
    },
    (error) => onError(error),
  );
}

/**
 * Atomically updates a lock's status and records an audit activity entry
 * using a single Firestore batched write.
 */
export async function toggleLockStatus(
  lockId: string,
  currentStatus: LockStatus,
  userId: string,
): Promise<LockStatus> {
  const nextStatus: LockStatus =
    currentStatus === 'locked' ? 'unlocked' : 'locked';

  const lockRef = doc(db, LOCKS_COLLECTION, lockId);
  const activityRef = doc(
    collection(db, LOCKS_COLLECTION, lockId, ACTIVITIES_SUBCOLLECTION),
  );

  const batch = writeBatch(db);
  batch.update(lockRef, {
    status: nextStatus,
    updatedAt: serverTimestamp(),
  });
  batch.set(activityRef, {
    action: nextStatus,
    by: userId,
    createdAt: serverTimestamp(),
  });

  await batch.commit();
  return nextStatus;
}

export async function createLock(input: NewLockInput): Promise<string> {
  const docRef = await addDoc(collection(db, LOCKS_COLLECTION), {
    name: input.name.trim(),
    serial: input.serial.trim(),
    status: input.status,
    battery: input.battery,
    updatedAt: serverTimestamp(),
  });
  return docRef.id;
}
