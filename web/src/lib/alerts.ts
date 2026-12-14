import {
  describeSignalQuality,
  isFirmwareUpdateAvailable,
  resolveLockModel,
} from '@/lib/lockModels';
import { isLowBattery } from '@/lib/validation';
import type { SmartLock } from '@/types/lock';

export type AlertCategory = 'security' | 'offline' | 'battery' | 'system';
export type AlertSeverity = 'critical' | 'warning' | 'info';

export type AlertActionType =
  | 'clear-failed-attempts'
  | 'clear-tamper'
  | 'reconnect'
  | 'inspect';

export interface PadlockAlert {
  id: string;
  lockId: string;
  lockName: string;
  lockSerial: string;
  zone: string;
  category: AlertCategory;
  severity: AlertSeverity;
  title: string;
  description: string;
  actionType: AlertActionType;
  actionLabel: string;
  timestamp: Date | null;
}

export interface AlertPreferences {
  security: boolean;
  offline: boolean;
  battery: boolean;
  system: boolean;
}

export const DEFAULT_ALERT_PREFS: AlertPreferences = {
  security: true,
  offline: true,
  battery: true,
  system: true,
};

const PREFS_STORAGE_KEY = 'smart-lock:alert-prefs';
const READ_IDS_STORAGE_KEY = 'smart-lock:read-alerts';

export function loadReadAlertIds(): Set<string> {
  try {
    const raw = window.localStorage.getItem(READ_IDS_STORAGE_KEY);
    if (!raw) return new Set();
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed)
      ? new Set(parsed.filter((v): v is string => typeof v === 'string'))
      : new Set();
  } catch {
    return new Set();
  }
}

export function saveReadAlertIds(ids: Set<string>): void {
  try {
    window.localStorage.setItem(
      READ_IDS_STORAGE_KEY,
      JSON.stringify(Array.from(ids)),
    );
    window.dispatchEvent(new CustomEvent('smart-lock:alert-read-changed'));
  } catch {
    // Ignore storage quota errors
  }
}

export function loadAlertPreferences(): AlertPreferences {
  try {
    const raw = window.localStorage.getItem(PREFS_STORAGE_KEY);
    if (!raw) return DEFAULT_ALERT_PREFS;
    const parsed = JSON.parse(raw) as Partial<AlertPreferences>;
    return {
      security: parsed.security ?? true,
      offline: parsed.offline ?? true,
      battery: parsed.battery ?? true,
      system: parsed.system ?? true,
    };
  } catch {
    return DEFAULT_ALERT_PREFS;
  }
}

export function saveAlertPreferences(prefs: AlertPreferences): void {
  try {
    window.localStorage.setItem(PREFS_STORAGE_KEY, JSON.stringify(prefs));
    window.dispatchEvent(new CustomEvent('smart-lock:alert-prefs-changed'));
  } catch {
    // Ignore storage quota errors
  }
}

const SEVERITY_ORDER: Record<AlertSeverity, number> = {
  critical: 0,
  warning: 1,
  info: 2,
};

export function buildPadlockAlerts(
  locks: SmartLock[],
  prefs: AlertPreferences = DEFAULT_ALERT_PREFS,
): PadlockAlert[] {
  const alerts: PadlockAlert[] = [];

  for (const lock of locks) {
    const spec = resolveLockModel(lock.model);

    if (prefs.security && lock.tamperAlert) {
      alerts.push({
        id: `${lock.id}:tamper`,
        lockId: lock.id,
        lockName: lock.name,
        lockSerial: lock.serial,
        zone: lock.zone,
        category: 'security',
        severity: 'critical',
        title: `Tamper alert on ${lock.name}`,
        description:
          lock.tamperReason ||
          'Unusual shackle vibration or cut sensor trigger detected.',
        actionType: 'clear-tamper',
        actionLabel: 'Dismiss Tamper',
        timestamp: lock.updatedAt,
      });
    }

    if (prefs.security && lock.failedAttempts > 0) {
      const isLockout = lock.failedAttempts >= 3;
      alerts.push({
        id: `${lock.id}:failed-code`,
        lockId: lock.id,
        lockName: lock.name,
        lockSerial: lock.serial,
        zone: lock.zone,
        category: 'security',
        severity: isLockout ? 'critical' : 'warning',
        title: `${lock.failedAttempts} failed access ${lock.failedAttempts === 1 ? 'attempt' : 'attempts'} on ${lock.name}`,
        description: isLockout
          ? 'Multiple wrong PIN / OTP attempts detected — temporary keypad lockout shield active.'
          : 'Invalid access PIN or credential entered. Review recent activity log.',
        actionType: 'clear-failed-attempts',
        actionLabel: 'Clear Alert',
        timestamp: lock.updatedAt,
      });
    }

    if (prefs.offline && !lock.online) {
      alerts.push({
        id: `${lock.id}:offline`,
        lockId: lock.id,
        lockName: lock.name,
        lockSerial: lock.serial,
        zone: lock.zone,
        category: 'offline',
        severity: 'critical',
        title: `${lock.name} is offline`,
        description: `No heartbeat from ${spec.protocol} radio (${lock.serial}). Remote lock/unlock is paused until reconnected.`,
        actionType: 'reconnect',
        actionLabel: 'Ping & Reconnect',
        timestamp: lock.updatedAt,
      });
    }

    if (prefs.battery && isLowBattery(lock.battery)) {
      const depleted = lock.battery <= 10;
      alerts.push({
        id: `${lock.id}:battery`,
        lockId: lock.id,
        lockName: lock.name,
        lockSerial: lock.serial,
        zone: lock.zone,
        category: 'battery',
        severity: depleted ? 'critical' : 'warning',
        title: depleted
          ? `Battery critically depleted (${lock.battery}%) — ${lock.name}`
          : `Low battery (${lock.battery}%) — ${lock.name}`,
        description: depleted
          ? 'Padlock may power down and lose radio link soon. Charge via USB-C or replace battery immediately.'
          : 'Battery is below 20%. Recharge soon (OTA firmware updates require at least 20%).',
        actionType: 'inspect',
        actionLabel: 'Charge Padlock',
        timestamp: lock.updatedAt,
      });
    }

    if (prefs.system && lock.online && lock.signalStrength < -75) {
      const sig = describeSignalQuality(lock.signalStrength);
      alerts.push({
        id: `${lock.id}:signal`,
        lockId: lock.id,
        lockName: lock.name,
        lockSerial: lock.serial,
        zone: lock.zone,
        category: 'system',
        severity: 'warning',
        title: `Weak signal (${lock.signalStrength} dBm · ${sig.label}) — ${lock.name}`,
        description: `Low ${spec.protocol} reception in ${lock.zone}. Move bridge closer or verify antenna line-of-sight.`,
        actionType: 'inspect',
        actionLabel: 'Inspect',
        timestamp: lock.updatedAt,
      });
    }

    if (
      prefs.system &&
      isFirmwareUpdateAvailable(lock.firmware, spec.latestFirmware)
    ) {
      alerts.push({
        id: `${lock.id}:firmware`,
        lockId: lock.id,
        lockName: lock.name,
        lockSerial: lock.serial,
        zone: lock.zone,
        category: 'system',
        severity: 'info',
        title: `Firmware ${spec.latestFirmware} available for ${lock.name}`,
        description: `Currently on ${lock.firmware}. ${spec.firmwareChangelog}`,
        actionType: 'inspect',
        actionLabel: 'Update Firmware',
        timestamp: lock.updatedAt,
      });
    }
  }

  return alerts.sort((a, b) => {
    const sevDiff = SEVERITY_ORDER[a.severity] - SEVERITY_ORDER[b.severity];
    if (sevDiff !== 0) return sevDiff;
    const tA = a.timestamp?.getTime() ?? 0;
    const tB = b.timestamp?.getTime() ?? 0;
    return tB - tA;
  });
}
