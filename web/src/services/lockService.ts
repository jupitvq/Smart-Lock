import {
  addDoc,
  collection,
  doc,
  limit,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  updateDoc,
  writeBatch,
  type Unsubscribe,
} from 'firebase/firestore';
import { db } from '@/lib/firebase';
import {
  generateGuestPin,
  hasCapability,
  resolveLockModel,
} from '@/lib/lockModels';
import type {
  ActivityFirestoreData,
  LockActivity,
  LockFeatures,
  LockFirestoreData,
  LockStatus,
  NewLockInput,
  SmartLock,
} from '@/types/lock';

const LOCKS_COLLECTION = 'locks';
const ACTIVITIES_SUBCOLLECTION = 'activities';

function mapLock(id: string, data: LockFirestoreData): SmartLock {
  const spec = resolveLockModel(data.model);
  return {
    id,
    name: data.name,
    serial: data.serial,
    status: data.status,
    battery: data.battery,
    model: spec.id,
    zone: data.zone || data.room || 'Warehouse',
    firmware: data.firmware || spec.firmware,
    signalStrength:
      typeof data.signalStrength === 'number' ? data.signalStrength : -52,
    guestPin: data.guestPin,
    features: {
      ...spec.defaultFeatures,
      ...(data.features ?? {}),
    },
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
 * Atomically updates a padlock's status and records an audit activity entry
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
  const spec = resolveLockModel(input.model);
  const payload: Record<string, unknown> = {
    name: input.name.trim(),
    serial: input.serial.trim(),
    status: input.status,
    battery: input.battery,
    model: spec.id,
    zone: input.zone?.trim() || 'Warehouse',
    firmware: spec.firmware,
    signalStrength: -48,
    features: {
      ...spec.defaultFeatures,
      ...(input.features ?? {}),
    },
    updatedAt: serverTimestamp(),
  };

  if (hasCapability(spec.id, 'guestPin')) {
    payload.guestPin = generateGuestPin();
  }

  const docRef = await addDoc(collection(db, LOCKS_COLLECTION), payload);
  return docRef.id;
}

export async function updateLockFeatures(
  lockId: string,
  nextFeatures: LockFeatures,
  extra?: { guestPin?: string },
): Promise<void> {
  const lockRef = doc(db, LOCKS_COLLECTION, lockId);
  await updateDoc(lockRef, {
    features: nextFeatures,
    ...(extra?.guestPin ? { guestPin: extra.guestPin } : {}),
    updatedAt: serverTimestamp(),
  });
}
