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

export type ActivityMethod =
  | 'manual'
  | 'schedule'
  | 'automation'
  | 'uwb'
  | 'biometric'
  | 'nfc'
  | 'pin';

export type ActivitySource = 'web' | 'mobile' | 'padlock' | 'automation';

export type DayCode = 'Mon' | 'Tue' | 'Wed' | 'Thu' | 'Fri' | 'Sat' | 'Sun';

export type AutomationKind = 'schedule' | 'conditional';

export type AutomationCondition =
  | 'always'
  | 'is_unlocked'
  | 'is_locked'
  | 'battery_low'
  | 'wrong_pin'
  | 'tamper_detected'
  | 'signal_weak'
  | 'is_offline';

export type AutomationTimeMode = 'at_time' | 'time_window' | 'anytime';

export type AutomationAction =
  | 'lock'
  | 'unlock'
  | 'arm_tamper'
  | 'rotate_pin'
  | 'alert_notify';

export interface LockAutomationRule {
  id: string;
  name: string;
  kind: AutomationKind;
  enabled: boolean;
  days: DayCode[];
  timeMode: AutomationTimeMode;
  startTime: string; // HH:mm (24h)
  endTime?: string; // HH:mm (24h) for time_window
  condition: AutomationCondition;
  action: AutomationAction;
  lastTriggeredAt?: string;
  triggerCount?: number;
  createdAt: string;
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
  automations: LockAutomationRule[];
  guestPin?: string;
  features: LockFeatures;
  updatedAt: Date | null;
}

export interface LockActivity {
  id: string;
  action: LockStatus;
  by: string;
  createdAt: Date | null;
  method: ActivityMethod;
  source: ActivitySource;
  actorName?: string;
  note?: string;
  batteryAtTime?: number;
  signalAtTime?: number;
  ruleName?: string;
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
  automations?: LockAutomationRule[];
  guestPin?: string;
  features?: LockFeatures;
  updatedAt?: Timestamp | null;
}

export interface ActivityFirestoreData {
  action: LockStatus;
  by: string;
  createdAt?: Timestamp | null;
  method?: ActivityMethod;
  source?: ActivitySource;
  actorName?: string;
  note?: string;
  batteryAtTime?: number;
  signalAtTime?: number;
  ruleName?: string;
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
