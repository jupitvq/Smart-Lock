import type { Timestamp } from 'firebase/firestore';

export type LockStatus = 'locked' | 'unlocked';

export type LockModelId =
  | 'uwb-shackle'
  | 'bio-padlock'
  | 'titan-vault'
  | 'solar-padlock'
  | 'cargo-scan'
  | 'core-mini';

export interface LockFeatures {
  autoLockEnabled?: boolean;
  autoLockSeconds?: number;
  biometricEnabled?: boolean;
  proximityUnlockEnabled?: boolean;
  proximityRangeMeters?: number;
  nfcEnabled?: boolean;
  tamperAlarmEnabled?: boolean;
  dualAuthEnabled?: boolean;
  solarBoostEnabled?: boolean;
  dropSensorEnabled?: boolean;
}

export type SharedAccessRole = 'admin' | 'operator' | 'guest';

export interface SharedAccessEntry {
  id: string;
  name: string;
  email: string;
  role: SharedAccessRole;
  expiresLabel: string;
  grantedAt: string;
}

export interface SmartLock {
  id: string;
  name: string;
  serial: string;
  status: LockStatus;
  battery: number;
  model: LockModelId;
  zone: string;
  firmware: string;
  signalStrength: number;
  online: boolean;
  failedAttempts: number;
  tamperAlert: boolean;
  tamperReason?: string;
  sharedUsers: SharedAccessEntry[];
  guestPin?: string;
  features: LockFeatures;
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
  model?: LockModelId;
  zone?: string;
  room?: string;
  firmware?: string;
  signalStrength?: number;
  online?: boolean;
  failedAttempts?: number;
  tamperAlert?: boolean;
  tamperReason?: string;
  sharedUsers?: SharedAccessEntry[];
  guestPin?: string;
  features?: LockFeatures;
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
  model: LockModelId;
  zone?: string;
  signalStrength?: number;
  features?: LockFeatures;
}
