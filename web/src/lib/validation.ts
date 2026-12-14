import type { LockStatus } from '../types/lock';

export const SERIAL_REGEX = /^LK[0-9]{6}$/;
export const LOW_BATTERY_THRESHOLD = 20;

export interface AddLockFormValues {
  name: string;
  serial: string;
  battery: string;
  status: LockStatus;
}

export interface AddLockValidationErrors {
  name?: string;
  serial?: string;
  battery?: string;
  status?: string;
}

export function validateNewLockForm(values: AddLockFormValues): AddLockValidationErrors {
  const errors: AddLockValidationErrors = {};

  const trimmedName = values.name.trim();
  if (!trimmedName) {
    errors.name = 'Lock name is required.';
  } else if (trimmedName.length > 100) {
    errors.name = 'Lock name must be 100 characters or fewer.';
  }

  const trimmedSerial = values.serial.trim();
  if (!trimmedSerial) {
    errors.serial = 'Serial number is required.';
  } else if (!SERIAL_REGEX.test(trimmedSerial)) {
    errors.serial = 'Serial must be "LK" followed by 6 digits (e.g., LK000123).';
  }

  const trimmedBattery = values.battery.trim();
  if (!trimmedBattery) {
    errors.battery = 'Battery level is required.';
  } else {
    const parsed = Number(trimmedBattery);
    if (!Number.isFinite(parsed) || !Number.isInteger(parsed)) {
      errors.battery = 'Battery must be a whole number between 0 and 100.';
    } else if (parsed < 0 || parsed > 100) {
      errors.battery = 'Battery must be between 0 and 100.';
    }
  }

  if (values.status !== 'locked' && values.status !== 'unlocked') {
    errors.status = 'Status must be either locked or unlocked.';
  }

  return errors;
}

export function isLowBattery(battery: number): boolean {
  return battery < LOW_BATTERY_THRESHOLD;
}

export function formatTimestamp(date: Date | null): string {
  if (!date) return 'Just now';
  return new Intl.DateTimeFormat(undefined, {
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(date);
}

export function formatRelativeTime(date: Date | null): string {
  if (!date) return 'just now';
  const diffSeconds = Math.floor((Date.now() - date.getTime()) / 1000);
  if (diffSeconds < 10) return 'just now';
  if (diffSeconds < 60) return `${diffSeconds}s ago`;
  const diffMinutes = Math.floor(diffSeconds / 60);
  if (diffMinutes < 60) return `${diffMinutes}m ago`;
  const diffHours = Math.floor(diffMinutes / 60);
  if (diffHours < 24) return `${diffHours}h ago`;
  const diffDays = Math.floor(diffHours / 24);
  return `${diffDays}d ago`;
}
