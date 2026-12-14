import type { Timestamp } from 'firebase/firestore';

export type LockStatus = 'locked' | 'unlocked';

export interface SmartLock {
  id: string;
  name: string;
  serial: string;
  status: LockStatus;
  battery: number;
  updatedAt: Date | null;
}

export interface LockActivity {
  id: string;
  action: LockStatus;
  by: string;
  createdAt: Date | null;
}

export interface LockFirestoreData {
  name: string;
  serial: string;
  status: LockStatus;
  battery: number;
  updatedAt?: Timestamp | null;
}

export interface ActivityFirestoreData {
  action: LockStatus;
  by: string;
  createdAt?: Timestamp | null;
}

export interface NewLockInput {
  name: string;
  serial: string;
  status: LockStatus;
  battery: number;
}
