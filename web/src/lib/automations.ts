import type {
  AutomationAction,
  AutomationCondition,
  AutomationKind,
  AutomationTimeMode,
  DayCode,
  LockAutomationRule,
  SmartLock,
} from '@/types/lock';

export const ALL_DAYS: readonly DayCode[] = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

export const WEEKDAYS: readonly DayCode[] = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
export const WEEKENDS: readonly DayCode[] = ['Sat', 'Sun'];

export const CONDITION_OPTIONS: ReadonlyArray<{
  value: AutomationCondition;
  label: string;
  shortLabel: string;
  description: string;
}> = [
  {
    value: 'is_unlocked',
    label: 'Padlock is unlocked',
    shortLabel: 'Padlock unlocked',
    description: 'Triggers when shackle is left open',
  },
  {
    value: 'is_locked',
    label: 'Padlock is locked',
    shortLabel: 'Padlock locked',
    description: 'Triggers when shackle is secured',
  },
  {
    value: 'battery_low',
    label: 'Battery drops below 20%',
    shortLabel: 'Battery < 20%',
    description: 'Protects asset before cell drains',
  },
  {
    value: 'wrong_pin',
    label: 'Wrong PIN attempt detected',
    shortLabel: 'Wrong PIN >= 1',
    description: 'Responds to failed keypad credentials',
  },
  {
    value: 'tamper_detected',
    label: 'Tamper or shock alert active',
    shortLabel: 'Tamper alert',
    description: 'Reacts to shackle cut or shock trigger',
  },
  {
    value: 'signal_weak',
    label: 'Signal is weak (< -75 dBm)',
    shortLabel: 'Weak signal',
    description: 'Handles degraded radio reception',
  },
  {
    value: 'is_offline',
    label: 'Padlock goes offline',
    shortLabel: 'Device offline',
    description: 'Alerts when heartbeat is lost',
  },
];

export const ACTION_OPTIONS: ReadonlyArray<{
  value: AutomationAction;
  label: string;
  shortLabel: string;
  description: string;
}> = [
  {
    value: 'lock',
    label: 'Auto-Lock Padlock',
    shortLabel: 'Auto-Lock',
    description: 'Secure shackle & record audit entry',
  },
  {
    value: 'unlock',
    label: 'Auto-Unlock Padlock',
    shortLabel: 'Auto-Unlock',
    description: 'Open shackle & record audit entry',
  },
  {
    value: 'arm_tamper',
    label: 'Arm Tamper Siren & 15s Relock',
    shortLabel: 'Arm Siren + 15s',
    description: 'Enables tamper alarm & tight auto-relock',
  },
  {
    value: 'rotate_pin',
    label: 'Rotate Temporary OTP PIN',
    shortLabel: 'Rotate PIN',
    description: 'Generates fresh 6-digit guest/courier PIN',
  },
  {
    value: 'alert_notify',
    label: 'Send High-Priority Alert',
    shortLabel: 'Send Alert',
    description: 'Logs urgent notification for operators',
  },
];

export interface AutomationPreset {
  id: string;
  name: string;
  summary: string;
  kind: AutomationKind;
  days: DayCode[];
  timeMode: AutomationTimeMode;
  startTime: string;
  endTime?: string;
  condition: AutomationCondition;
  action: AutomationAction;
}

export const AUTOMATION_PRESETS: readonly AutomationPreset[] = [
  {
    id: 'preset-night-guard',
    name: 'Night Lockout Guard',
    summary: 'IF unlocked during 22:00–06:00 (Daily) THEN Auto-Lock',
    kind: 'conditional',
    days: [...ALL_DAYS],
    timeMode: 'time_window',
    startTime: '22:00',
    endTime: '06:00',
    condition: 'is_unlocked',
    action: 'lock',
  },
  {
    id: 'preset-morning-open',
    name: 'Morning Shift Auto-Unlock',
    summary: 'EVERY Mon–Fri at 07:30 THEN Auto-Unlock',
    kind: 'schedule',
    days: [...WEEKDAYS],
    timeMode: 'at_time',
    startTime: '07:30',
    condition: 'always',
    action: 'unlock',
  },
  {
    id: 'preset-evening-lock',
    name: 'Closing Time Auto-Lock',
    summary: 'EVERY Mon–Fri at 18:30 THEN Auto-Lock',
    kind: 'schedule',
    days: [...WEEKDAYS],
    timeMode: 'at_time',
    startTime: '18:30',
    condition: 'always',
    action: 'lock',
  },
  {
    id: 'preset-low-battery',
    name: 'Low Battery Fail-Safe Lock',
    summary: 'IF battery < 20% anytime THEN Auto-Lock',
    kind: 'conditional',
    days: [...ALL_DAYS],
    timeMode: 'anytime',
    startTime: '00:00',
    condition: 'battery_low',
    action: 'lock',
  },
  {
    id: 'preset-after-hours-pin',
    name: 'After-Hours Wrong PIN Defense',
    summary: 'IF wrong PIN during 20:00–06:00 THEN Arm Siren & 15s Relock',
    kind: 'conditional',
    days: [...ALL_DAYS],
    timeMode: 'time_window',
    startTime: '20:00',
    endTime: '06:00',
    condition: 'wrong_pin',
    action: 'arm_tamper',
  },
];

export function getConditionLabel(condition: AutomationCondition): string {
  if (condition === 'always') return 'Scheduled time reached';
  return (
    CONDITION_OPTIONS.find((c) => c.value === condition)?.label ?? condition
  );
}

export function getConditionShortLabel(condition: AutomationCondition): string {
  if (condition === 'always') return 'Scheduled';
  return (
    CONDITION_OPTIONS.find((c) => c.value === condition)?.shortLabel ??
    condition
  );
}

export function getActionLabel(action: AutomationAction): string {
  return ACTION_OPTIONS.find((a) => a.value === action)?.label ?? action;
}

export function getActionShortLabel(action: AutomationAction): string {
  return ACTION_OPTIONS.find((a) => a.value === action)?.shortLabel ?? action;
}

export function formatDaysSummary(days: readonly DayCode[]): string {
  if (days.length === 0 || days.length === 7) return 'Daily';
  const set = new Set(days);
  if (
    days.length === 5 &&
    WEEKDAYS.every((d) => set.has(d))
  ) {
    return 'Weekdays';
  }
  if (
    days.length === 2 &&
    WEEKENDS.every((d) => set.has(d))
  ) {
    return 'Weekends';
  }
  return ALL_DAYS.filter((d) => set.has(d)).join(', ');
}

export function formatTimeClause(rule: Pick<LockAutomationRule, 'timeMode' | 'startTime' | 'endTime' | 'days'>): string {
  const daysText = formatDaysSummary(rule.days);
  if (rule.timeMode === 'anytime') {
    return daysText === 'Daily' ? 'Anytime' : `Anytime (${daysText})`;
  }
  if (rule.timeMode === 'time_window') {
    return `${rule.startTime}–${rule.endTime || '06:00'} (${daysText})`;
  }
  return `at ${rule.startTime} (${daysText})`;
}

export function describeAutomationRule(
  rule: Pick<
    LockAutomationRule,
    'kind' | 'condition' | 'timeMode' | 'startTime' | 'endTime' | 'days' | 'action'
  >,
): string {
  const whenPart = formatTimeClause(rule);
  const thenPart = getActionLabel(rule.action);
  if (rule.kind === 'schedule' || rule.condition === 'always') {
    return `EVERY ${whenPart} → ${thenPart}`;
  }
  return `IF ${getConditionLabel(rule.condition)} WHEN ${whenPart} → ${thenPart}`;
}

function getDayCode(date: Date): DayCode {
  // Date.getDay(): 0 = Sun, 1 = Mon ... 6 = Sat
  const map: DayCode[] = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  return map[date.getDay()];
}

function parseMinutes(hhmm: string): number {
  const [hStr, mStr] = hhmm.split(':');
  const h = Number(hStr);
  const m = Number(mStr);
  if (Number.isNaN(h) || Number.isNaN(m)) return 0;
  return Math.max(0, Math.min(23, h)) * 60 + Math.max(0, Math.min(59, m));
}

export function matchesTimeSchedule(
  rule: Pick<LockAutomationRule, 'days' | 'timeMode' | 'startTime' | 'endTime'>,
  now: Date = new Date(),
): boolean {
  const today = getDayCode(now);
  const activeDays = rule.days.length > 0 ? rule.days : ALL_DAYS;
  if (!activeDays.includes(today)) return false;

  if (rule.timeMode === 'anytime') return true;

  const nowMinutes = now.getHours() * 60 + now.getMinutes();
  const startMinutes = parseMinutes(rule.startTime);

  if (rule.timeMode === 'at_time') {
    return nowMinutes === startMinutes;
  }

  const endMinutes = parseMinutes(rule.endTime || '06:00');
  if (startMinutes === endMinutes) return true;
  if (startMinutes < endMinutes) {
    return nowMinutes >= startMinutes && nowMinutes <= endMinutes;
  }
  // Overnight window (e.g. 22:00 – 06:00)
  return nowMinutes >= startMinutes || nowMinutes <= endMinutes;
}

export function matchesLockCondition(
  condition: AutomationCondition,
  lock: SmartLock,
): boolean {
  switch (condition) {
    case 'always':
      return true;
    case 'is_unlocked':
      return lock.status === 'unlocked';
    case 'is_locked':
      return lock.status === 'locked';
    case 'battery_low':
      return lock.battery < 20;
    case 'wrong_pin':
      return lock.failedAttempts > 0;
    case 'tamper_detected':
      return lock.tamperAlert;
    case 'signal_weak':
      return lock.online && lock.signalStrength < -75;
    case 'is_offline':
      return !lock.online;
    default:
      return false;
  }
}

export interface AutomationEvaluation {
  dayAndTimeMatch: boolean;
  conditionMatch: boolean;
  readyToTrigger: boolean;
  reason: string;
}

export function evaluateAutomationRule(
  rule: LockAutomationRule,
  lock: SmartLock,
  now: Date = new Date(),
): AutomationEvaluation {
  if (!rule.enabled) {
    return {
      dayAndTimeMatch: false,
      conditionMatch: false,
      readyToTrigger: false,
      reason: 'Rule is paused',
    };
  }

  const dayAndTimeMatch = matchesTimeSchedule(rule, now);
  const conditionMatch = matchesLockCondition(rule.condition, lock);
  const readyToTrigger = dayAndTimeMatch && conditionMatch;

  if (readyToTrigger) {
    return {
      dayAndTimeMatch,
      conditionMatch,
      readyToTrigger,
      reason: 'Matched live state & schedule now',
    };
  }
  if (!conditionMatch && !dayAndTimeMatch) {
    return {
      dayAndTimeMatch,
      conditionMatch,
      readyToTrigger,
      reason: 'Waiting for condition & time window',
    };
  }
  if (!conditionMatch) {
    return {
      dayAndTimeMatch,
      conditionMatch,
      readyToTrigger,
      reason: 'Time active · condition not met',
    };
  }
  return {
    dayAndTimeMatch,
    conditionMatch,
    readyToTrigger,
    reason: 'Condition met · outside time window',
  };
}

export function isActionEffectiveOnLock(
  action: AutomationAction,
  lock: SmartLock,
): boolean {
  if (action === 'lock') return lock.online && lock.status === 'unlocked';
  if (action === 'unlock') return lock.online && lock.status === 'locked';
  if (action === 'arm_tamper') {
    return !(
      lock.features.tamperAlarmEnabled &&
      lock.features.autoLockEnabled &&
      (lock.features.autoLockSeconds ?? 30) <= 15
    );
  }
  return true;
}

export function canAutoRunRuleNow(
  rule: LockAutomationRule,
  lock: SmartLock,
  now: Date = new Date(),
): boolean {
  const evalResult = evaluateAutomationRule(rule, lock, now);
  if (!evalResult.readyToTrigger) return false;
  if (!isActionEffectiveOnLock(rule.action, lock)) return false;

  if (rule.lastTriggeredAt) {
    const lastMs = Date.parse(rule.lastTriggeredAt);
    if (!Number.isNaN(lastMs)) {
      const elapsedMs = now.getTime() - lastMs;
      const minCooldownMs = rule.timeMode === 'at_time' ? 90_000 : 300_000;
      if (elapsedMs < minCooldownMs) return false;
    }
  }
  return true;
}
