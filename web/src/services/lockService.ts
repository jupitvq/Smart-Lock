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
  ActivityMethod,
  ActivitySource,
  LockActivity,
  LockAutomationRule,
  LockFeatures,
  LockFirestoreData,
  LockStatus,
  NewLockInput,
  SharedAccessEntry,
  SmartLock,
} from '@/types/lock';
import { describeAutomationRule } from '@/lib/automations';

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
    automations: Array.isArray(data.automations) ? data.automations : [],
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
    method: data.method ?? 'manual',
    source: data.source ?? 'web',
    actorName: data.actorName,
    note: data.note,
    batteryAtTime:
      typeof data.batteryAtTime === 'number' ? data.batteryAtTime : undefined,
    signalAtTime:
      typeof data.signalAtTime === 'number' ? data.signalAtTime : undefined,
    ruleName: data.ruleName,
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

export interface ActivityMetaInput {
  method?: ActivityMethod;
  source?: ActivitySource;
  actorName?: string;
  note?: string;
  batteryAtTime?: number;
  signalAtTime?: number;
  ruleName?: string;
}

/**
 * Atomically updates a padlock's status and records an audit activity entry
 * using a single Firestore batched write.
 */
export async function toggleLockStatus(
  lockId: string,
  currentStatus: LockStatus,
  userId: string,
  meta?: ActivityMetaInput,
): Promise<LockStatus> {
  const nextStatus: LockStatus =
    currentStatus === 'locked' ? 'unlocked' : 'locked';

  const lockRef = doc(db, LOCKS_COLLECTION, lockId);
  const activityRef = doc(
    collection(db, LOCKS_COLLECTION, lockId, ACTIVITIES_SUBCOLLECTION),
  );

  const activityDoc: Record<string, unknown> = {
    action: nextStatus,
    by: userId,
    createdAt: serverTimestamp(),
    method: meta?.method ?? 'manual',
    source: meta?.source ?? 'web',
  };
  if (meta?.actorName) activityDoc.actorName = meta.actorName;
  if (meta?.note) activityDoc.note = meta.note;
  if (typeof meta?.batteryAtTime === 'number') {
    activityDoc.batteryAtTime = meta.batteryAtTime;
  }
  if (typeof meta?.signalAtTime === 'number') {
    activityDoc.signalAtTime = meta.signalAtTime;
  }
  if (meta?.ruleName) activityDoc.ruleName = meta.ruleName;

  const batch = writeBatch(db);
  batch.update(lockRef, {
    status: nextStatus,
    updatedAt: serverTimestamp(),
  });
  batch.set(activityRef, activityDoc);

  await batch.commit();
  return nextStatus;
}

/**
 * Executes an automation rule against a padlock and persists trigger telemetry.
 * For lock/unlock actions, uses a single atomic batched write (status + activity).
 */
export async function executeAutomationRule(
  lock: SmartLock,
  rule: LockAutomationRule,
  userId: string,
): Promise<{ executed: boolean; summary: string }> {
  const nowIso = new Date().toISOString();
  const nextAutomations = lock.automations.map((r) =>
    r.id === rule.id
      ? {
          ...r,
          lastTriggeredAt: nowIso,
          triggerCount: (r.triggerCount ?? 0) + 1,
        }
      : r,
  );
  const lockRef = doc(db, LOCKS_COLLECTION, lock.id);
  const ruleDescription = describeAutomationRule(rule);

  if (rule.action === 'lock' || rule.action === 'unlock') {
    if (!lock.online) {
      return {
        executed: false,
        summary: `Skipped "${rule.name}" — ${lock.name} is offline.`,
      };
    }
    const targetStatus: LockStatus =
      rule.action === 'lock' ? 'locked' : 'unlocked';
    const activityRef = doc(
      collection(db, LOCKS_COLLECTION, lock.id, ACTIVITIES_SUBCOLLECTION),
    );
    const batch = writeBatch(db);
    batch.update(lockRef, {
      status: targetStatus,
      automations: nextAutomations,
      updatedAt: serverTimestamp(),
    });
    batch.set(activityRef, {
      action: targetStatus,
      by: userId,
      createdAt: serverTimestamp(),
      method: rule.kind === 'schedule' ? 'schedule' : 'automation',
      source: 'automation',
      actorName: rule.name,
      ruleName: rule.name,
      note: ruleDescription,
      batteryAtTime: lock.battery,
      signalAtTime: lock.signalStrength,
    });
    await batch.commit();
    return {
      executed: true,
      summary: `"${rule.name}" ${targetStatus} ${lock.name} (${ruleDescription}).`,
    };
  }

  if (rule.action === 'arm_tamper') {
    await updateDoc(lockRef, {
      features: {
        ...lock.features,
        tamperAlarmEnabled: true,
        autoLockEnabled: true,
        autoLockSeconds: 15,
      },
      automations: nextAutomations,
      updatedAt: serverTimestamp(),
    });
    return {
      executed: true,
      summary: `"${rule.name}" armed tamper siren & 15s auto-relock on ${lock.name}.`,
    };
  }

  if (rule.action === 'rotate_pin') {
    const newPin = generateGuestPin();
    await updateDoc(lockRef, {
      guestPin: newPin,
      automations: nextAutomations,
      updatedAt: serverTimestamp(),
    });
    return {
      executed: true,
      summary: `"${rule.name}" rotated temporary OTP PIN to ${newPin} on ${lock.name}.`,
    };
  }

  // alert_notify
  await updateDoc(lockRef, {
    automations: nextAutomations,
    updatedAt: serverTimestamp(),
  });
  return {
    executed: true,
    summary: `High-priority automation alert dispatched for "${lock.name}" (${rule.name}).`,
  };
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
    automations: [],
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
  automations?: LockAutomationRule[];
}

export async function updateLockConfig(
  lockId: string,
  patch: LockConfigUpdate,
): Promise<void> {
  const payload: Record<
    string,
    | string
    | number
    | boolean
    | SharedAccessEntry[]
    | LockAutomationRule[]
    | FieldValue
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
  if (patch.automations !== undefined) {
    payload.automations = patch.automations;
  }

  const lockRef = doc(db, LOCKS_COLLECTION, lockId);
  await updateDoc(lockRef, payload);
}

export async function deleteLock(lockId: string): Promise<void> {
  const lockRef = doc(db, LOCKS_COLLECTION, lockId);
  await deleteDoc(lockRef);
}
