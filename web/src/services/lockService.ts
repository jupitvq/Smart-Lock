import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  limit,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  updateDoc,
  writeBatch,
  type FieldValue,
  type Unsubscribe,
} from 'firebase/firestore';
import { db } from '@/lib/firebase';
import {
  generateGuestPin,
  generateRandomSignalStrength,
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
  SharedAccessEntry,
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
    zone: data.zone || data.room || 'Unassigned',
    firmware: data.firmware || spec.firmware,
    signalStrength:
      typeof data.signalStrength === 'number' ? data.signalStrength : -52,
    online: data.online !== false,
    failedAttempts:
      typeof data.failedAttempts === 'number' ? data.failedAttempts : 0,
    tamperAlert: Boolean(data.tamperAlert),
    tamperReason: data.tamperReason,
    sharedUsers: Array.isArray(data.sharedUsers) ? data.sharedUsers : [],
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
    zone: input.zone?.trim() || 'Unassigned',
    firmware: spec.firmware,
    signalStrength:
      typeof input.signalStrength === 'number'
        ? input.signalStrength
        : generateRandomSignalStrength(),
    online: true,
    failedAttempts: 0,
    tamperAlert: false,
    sharedUsers: [],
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

export interface LockConfigUpdate {
  name?: string;
  zone?: string;
  firmware?: string;
  battery?: number;
  online?: boolean;
  failedAttempts?: number;
  tamperAlert?: boolean;
  tamperReason?: string;
  sharedUsers?: SharedAccessEntry[];
}

export async function updateLockConfig(
  lockId: string,
  patch: LockConfigUpdate,
): Promise<void> {
  const payload: Record<
    string,
    string | number | boolean | SharedAccessEntry[] | FieldValue
  > = {
    updatedAt: serverTimestamp(),
  };

  if (patch.name !== undefined) {
    const trimmed = patch.name.trim();
    if (!trimmed || trimmed.length > 100) {
      throw new Error('Padlock name must be between 1 and 100 characters.');
    }
    payload.name = trimmed;
  }
  if (patch.zone !== undefined) {
    payload.zone = patch.zone.trim() || 'Unassigned';
  }
  if (patch.firmware !== undefined) {
    payload.firmware = patch.firmware.trim();
  }
  if (patch.battery !== undefined) {
    payload.battery = Math.min(100, Math.max(0, Math.round(patch.battery)));
  }
  if (patch.online !== undefined) {
    payload.online = patch.online;
  }
  if (patch.failedAttempts !== undefined) {
    payload.failedAttempts = Math.max(0, Math.round(patch.failedAttempts));
  }
  if (patch.tamperAlert !== undefined) {
    payload.tamperAlert = patch.tamperAlert;
  }
  if (patch.tamperReason !== undefined) {
    payload.tamperReason = patch.tamperReason;
  }
  if (patch.sharedUsers !== undefined) {
    payload.sharedUsers = patch.sharedUsers;
  }

  const lockRef = doc(db, LOCKS_COLLECTION, lockId);
  await updateDoc(lockRef, payload);
}

export async function deleteLock(lockId: string): Promise<void> {
  const lockRef = doc(db, LOCKS_COLLECTION, lockId);
  await deleteDoc(lockRef);
}
