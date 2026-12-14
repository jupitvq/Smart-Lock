import 'lock_model.dart';

const List<String> kAllDays = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> kWeekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
const List<String> kWeekends = <String>['Sat', 'Sun'];

enum AutomationKind {
  schedule('schedule', 'Schedule'),
  conditional('conditional', 'IF-THEN Rule');

  const AutomationKind(this.value, this.label);
  final String value;
  final String label;

  static AutomationKind fromString(String? raw) {
    return raw == 'schedule'
        ? AutomationKind.schedule
        : AutomationKind.conditional;
  }
}

enum AutomationCondition {
  always('always', 'Scheduled time reached', 'Scheduled'),
  isUnlocked('is_unlocked', 'Padlock is unlocked', 'Padlock unlocked'),
  isLocked('is_locked', 'Padlock is locked', 'Padlock locked'),
  batteryLow('battery_low', 'Battery drops below 20%', 'Battery < 20%'),
  wrongPin('wrong_pin', 'Wrong PIN attempt detected', 'Wrong PIN >= 1'),
  tamperDetected('tamper_detected', 'Tamper or shock alert active', 'Tamper alert'),
  signalWeak('signal_weak', 'Signal is weak (< -75 dBm)', 'Weak signal'),
  isOffline('is_offline', 'Padlock goes offline', 'Device offline');

  const AutomationCondition(this.value, this.label, this.shortLabel);
  final String value;
  final String label;
  final String shortLabel;

  static AutomationCondition fromString(String? raw) {
    for (final c in AutomationCondition.values) {
      if (c.value == raw) return c;
    }
    return AutomationCondition.isUnlocked;
  }
}

enum AutomationTimeMode {
  atTime('at_time', 'At exact time'),
  timeWindow('time_window', 'During time window'),
  anytime('anytime', 'Anytime (24/7)');

  const AutomationTimeMode(this.value, this.label);
  final String value;
  final String label;

  static AutomationTimeMode fromString(String? raw) {
    for (final m in AutomationTimeMode.values) {
      if (m.value == raw) return m;
    }
    return AutomationTimeMode.atTime;
  }
}

enum AutomationAction {
  lock('lock', 'Auto-Lock Padlock', 'Auto-Lock'),
  unlock('unlock', 'Auto-Unlock Padlock', 'Auto-Unlock'),
  armTamper('arm_tamper', 'Arm Tamper Siren & 15s Relock', 'Arm Siren + 15s'),
  rotatePin('rotate_pin', 'Rotate Temporary OTP PIN', 'Rotate PIN'),
  alertNotify('alert_notify', 'Send High-Priority Alert', 'Send Alert');

  const AutomationAction(this.value, this.label, this.shortLabel);
  final String value;
  final String label;
  final String shortLabel;

  static AutomationAction fromString(String? raw) {
    for (final a in AutomationAction.values) {
      if (a.value == raw) return a;
    }
    return AutomationAction.lock;
  }
}

class LockAutomationRule {
  const LockAutomationRule({
    required this.id,
    required this.name,
    required this.kind,
    required this.enabled,
    required this.days,
    required this.timeMode,
    required this.startTime,
    this.endTime,
    required this.condition,
    required this.action,
    this.lastTriggeredAt,
    this.triggerCount = 0,
    required this.createdAt,
  });

  final String id;
  final String name;
  final AutomationKind kind;
  final bool enabled;
  final List<String> days;
  final AutomationTimeMode timeMode;
  final String startTime; // HH:mm
  final String? endTime; // HH:mm
  final AutomationCondition condition;
  final AutomationAction action;
  final String? lastTriggeredAt;
  final int triggerCount;
  final String createdAt;

  LockAutomationRule copyWith({
    String? name,
    AutomationKind? kind,
    bool? enabled,
    List<String>? days,
    AutomationTimeMode? timeMode,
    String? startTime,
    String? endTime,
    AutomationCondition? condition,
    AutomationAction? action,
    String? lastTriggeredAt,
    int? triggerCount,
  }) {
    return LockAutomationRule(
      id: id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      enabled: enabled ?? this.enabled,
      days: days ?? this.days,
      timeMode: timeMode ?? this.timeMode,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      condition: condition ?? this.condition,
      action: action ?? this.action,
      lastTriggeredAt: lastTriggeredAt ?? this.lastTriggeredAt,
      triggerCount: triggerCount ?? this.triggerCount,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'name': name,
        'kind': kind.value,
        'enabled': enabled,
        'days': days,
        'timeMode': timeMode.value,
        'startTime': startTime,
        if (endTime != null && endTime!.isNotEmpty) 'endTime': endTime,
        'condition': condition.value,
        'action': action.value,
        if (lastTriggeredAt != null && lastTriggeredAt!.isNotEmpty)
          'lastTriggeredAt': lastTriggeredAt,
        'triggerCount': triggerCount,
        'createdAt': createdAt,
      };

  factory LockAutomationRule.fromMap(Map<String, dynamic> map) {
    final rawDays = map['days'];
    final daysList = rawDays is List
        ? rawDays.map((e) => e.toString()).where((d) => kAllDays.contains(d)).toList()
        : List<String>.from(kAllDays);

    return LockAutomationRule(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? 'Automation Rule',
      kind: AutomationKind.fromString(map['kind'] as String?),
      enabled: (map['enabled'] as bool?) ?? true,
      days: daysList.isEmpty ? List<String>.from(kAllDays) : daysList,
      timeMode: AutomationTimeMode.fromString(map['timeMode'] as String?),
      startTime: (map['startTime'] as String?) ?? '22:00',
      endTime: map['endTime'] as String?,
      condition: AutomationCondition.fromString(map['condition'] as String?),
      action: AutomationAction.fromString(map['action'] as String?),
      lastTriggeredAt: map['lastTriggeredAt'] as String?,
      triggerCount: (map['triggerCount'] as num?)?.round() ?? 0,
      createdAt: (map['createdAt'] as String?) ?? '',
    );
  }
}

class AutomationPreset {
  const AutomationPreset({
    required this.id,
    required this.name,
    required this.summary,
    required this.kind,
    required this.days,
    required this.timeMode,
    required this.startTime,
    this.endTime,
    required this.condition,
    required this.action,
  });

  final String id;
  final String name;
  final String summary;
  final AutomationKind kind;
  final List<String> days;
  final AutomationTimeMode timeMode;
  final String startTime;
  final String? endTime;
  final AutomationCondition condition;
  final AutomationAction action;
}

const List<AutomationPreset> kAutomationPresets = <AutomationPreset>[
  AutomationPreset(
    id: 'preset-night-guard',
    name: 'Night Lockout Guard',
    summary: 'IF unlocked during 22:00–06:00 (Daily) THEN Auto-Lock',
    kind: AutomationKind.conditional,
    days: kAllDays,
    timeMode: AutomationTimeMode.timeWindow,
    startTime: '22:00',
    endTime: '06:00',
    condition: AutomationCondition.isUnlocked,
    action: AutomationAction.lock,
  ),
  AutomationPreset(
    id: 'preset-morning-open',
    name: 'Morning Shift Auto-Unlock',
    summary: 'EVERY Mon–Fri at 07:30 THEN Auto-Unlock',
    kind: AutomationKind.schedule,
    days: kWeekdays,
    timeMode: AutomationTimeMode.atTime,
    startTime: '07:30',
    condition: AutomationCondition.always,
    action: AutomationAction.unlock,
  ),
  AutomationPreset(
    id: 'preset-evening-lock',
    name: 'Closing Time Auto-Lock',
    summary: 'EVERY Mon–Fri at 18:30 THEN Auto-Lock',
    kind: AutomationKind.schedule,
    days: kWeekdays,
    timeMode: AutomationTimeMode.atTime,
    startTime: '18:30',
    condition: AutomationCondition.always,
    action: AutomationAction.lock,
  ),
  AutomationPreset(
    id: 'preset-low-battery',
    name: 'Low Battery Fail-Safe Lock',
    summary: 'IF battery < 20% anytime THEN Auto-Lock',
    kind: AutomationKind.conditional,
    days: kAllDays,
    timeMode: AutomationTimeMode.anytime,
    startTime: '00:00',
    condition: AutomationCondition.batteryLow,
    action: AutomationAction.lock,
  ),
  AutomationPreset(
    id: 'preset-after-hours-pin',
    name: 'After-Hours Wrong PIN Defense',
    summary: 'IF wrong PIN during 20:00–06:00 THEN Arm Siren + 15s Relock',
    kind: AutomationKind.conditional,
    days: kAllDays,
    timeMode: AutomationTimeMode.timeWindow,
    startTime: '20:00',
    endTime: '06:00',
    condition: AutomationCondition.wrongPin,
    action: AutomationAction.armTamper,
  ),
];

String formatDaysSummary(List<String> days) {
  if (days.isEmpty || days.length == 7) return 'Daily';
  final set = days.toSet();
  if (days.length == 5 && kWeekdays.every(set.contains)) return 'Weekdays';
  if (days.length == 2 && kWeekends.every(set.contains)) return 'Weekends';
  return kAllDays.where(set.contains).join(', ');
}

String formatTimeClause(LockAutomationRule rule) {
  final daysText = formatDaysSummary(rule.days);
  if (rule.timeMode == AutomationTimeMode.anytime) {
    return daysText == 'Daily' ? 'Anytime' : 'Anytime ($daysText)';
  }
  if (rule.timeMode == AutomationTimeMode.timeWindow) {
    return '${rule.startTime}–${rule.endTime ?? '06:00'} ($daysText)';
  }
  return 'at ${rule.startTime} ($daysText)';
}

String describeAutomationRule(LockAutomationRule rule) {
  final whenPart = formatTimeClause(rule);
  final thenPart = rule.action.label;
  if (rule.kind == AutomationKind.schedule ||
      rule.condition == AutomationCondition.always) {
    return 'EVERY $whenPart → $thenPart';
  }
  return 'IF ${rule.condition.label} WHEN $whenPart → $thenPart';
}

String _dayCodeForDate(DateTime date) {
  // DateTime.weekday: 1 = Mon ... 7 = Sun
  return kAllDays[(date.weekday - 1).clamp(0, 6)];
}

int _parseMinutes(String hhmm) {
  final parts = hhmm.split(':');
  final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 0) : 0;
  final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  return h.clamp(0, 23) * 60 + m.clamp(0, 59);
}

bool matchesTimeSchedule(LockAutomationRule rule, {DateTime? now}) {
  final t = now ?? DateTime.now();
  final today = _dayCodeForDate(t);
  final activeDays = rule.days.isEmpty ? kAllDays : rule.days;
  if (!activeDays.contains(today)) return false;

  if (rule.timeMode == AutomationTimeMode.anytime) return true;

  final nowMins = t.hour * 60 + t.minute;
  final startMins = _parseMinutes(rule.startTime);

  if (rule.timeMode == AutomationTimeMode.atTime) {
    return nowMins == startMins;
  }

  final endMins = _parseMinutes(rule.endTime ?? '06:00');
  if (startMins == endMins) return true;
  if (startMins < endMins) {
    return nowMins >= startMins && nowMins <= endMins;
  }
  // Overnight window (e.g. 22:00 – 06:00)
  return nowMins >= startMins || nowMins <= endMins;
}

bool matchesLockCondition(AutomationCondition condition, SmartLock lock) {
  return switch (condition) {
    AutomationCondition.always => true,
    AutomationCondition.isUnlocked => !lock.isLocked,
    AutomationCondition.isLocked => lock.isLocked,
    AutomationCondition.batteryLow => lock.isLowBattery,
    AutomationCondition.wrongPin => lock.failedAttempts > 0,
    AutomationCondition.tamperDetected => lock.tamperAlert,
    AutomationCondition.signalWeak => lock.online && lock.signalStrength < -75,
    AutomationCondition.isOffline => lock.isOffline,
  };
}

class AutomationEvaluation {
  const AutomationEvaluation({
    required this.dayAndTimeMatch,
    required this.conditionMatch,
    required this.readyToTrigger,
    required this.reason,
  });

  final bool dayAndTimeMatch;
  final bool conditionMatch;
  final bool readyToTrigger;
  final String reason;
}

AutomationEvaluation evaluateAutomationRule(
  LockAutomationRule rule,
  SmartLock lock, {
  DateTime? now,
}) {
  if (!rule.enabled) {
    return const AutomationEvaluation(
      dayAndTimeMatch: false,
      conditionMatch: false,
      readyToTrigger: false,
      reason: 'Rule is paused',
    );
  }

  final timeMatch = matchesTimeSchedule(rule, now: now);
  final condMatch = matchesLockCondition(rule.condition, lock);
  final ready = timeMatch && condMatch;

  if (ready) {
    return AutomationEvaluation(
      dayAndTimeMatch: timeMatch,
      conditionMatch: condMatch,
      readyToTrigger: true,
      reason: 'Matched live state & schedule now',
    );
  }
  if (!condMatch && !timeMatch) {
    return const AutomationEvaluation(
      dayAndTimeMatch: false,
      conditionMatch: false,
      readyToTrigger: false,
      reason: 'Waiting for condition & time window',
    );
  }
  if (!condMatch) {
    return const AutomationEvaluation(
      dayAndTimeMatch: true,
      conditionMatch: false,
      readyToTrigger: false,
      reason: 'Time active · condition not met',
    );
  }
  return const AutomationEvaluation(
    dayAndTimeMatch: false,
    conditionMatch: true,
    readyToTrigger: false,
    reason: 'Condition met · outside time window',
  );
}
