import 'package:material_ui/material_ui.dart';

import 'lock_model.dart';

enum AlertCategory {
  security,
  offline,
  battery,
  system;

  String get label => switch (this) {
        AlertCategory.security => 'Security',
        AlertCategory.offline => 'Offline',
        AlertCategory.battery => 'Battery',
        AlertCategory.system => 'System',
      };
}

enum AlertSeverity {
  critical,
  warning,
  info;

  int get rank => switch (this) {
        AlertSeverity.critical => 0,
        AlertSeverity.warning => 1,
        AlertSeverity.info => 2,
      };
}

enum AlertActionType {
  clearFailedAttempts,
  clearTamper,
  reconnect,
  inspect,
}

class PadlockAlert {
  const PadlockAlert({
    required this.id,
    required this.lock,
    required this.category,
    required this.severity,
    required this.title,
    required this.description,
    required this.actionType,
    required this.actionLabel,
  });

  final String id;
  final SmartLock lock;
  final AlertCategory category;
  final AlertSeverity severity;
  final String title;
  final String description;
  final AlertActionType actionType;
  final String actionLabel;
}

class AlertPreferences {
  const AlertPreferences({
    this.security = true,
    this.offline = true,
    this.battery = true,
    this.system = true,
  });

  final bool security;
  final bool offline;
  final bool battery;
  final bool system;

  AlertPreferences copyWith({
    bool? security,
    bool? offline,
    bool? battery,
    bool? system,
  }) {
    return AlertPreferences(
      security: security ?? this.security,
      offline: offline ?? this.offline,
      battery: battery ?? this.battery,
      system: system ?? this.system,
    );
  }
}

class AlertPreferencesController extends ValueNotifier<AlertPreferences> {
  AlertPreferencesController() : super(const AlertPreferences());

  void update(AlertPreferences next) {
    value = next;
  }
}

class ReadNotificationsController extends ValueNotifier<Set<String>> {
  ReadNotificationsController() : super(<String>{});

  bool isRead(String alertId) => value.contains(alertId);

  void markRead(String alertId) {
    if (value.contains(alertId)) return;
    value = {...value, alertId};
  }

  void toggleRead(String alertId) {
    final next = {...value};
    if (next.contains(alertId)) {
      next.remove(alertId);
    } else {
      next.add(alertId);
    }
    value = next;
  }

  void markAllRead(Iterable<String> alertIds) {
    value = {...value, ...alertIds};
  }
}

List<PadlockAlert> buildPadlockAlerts(
  List<SmartLock> locks, {
  AlertPreferences prefs = const AlertPreferences(),
}) {
  final alerts = <PadlockAlert>[];

  for (final lock in locks) {
    if (prefs.security && lock.tamperAlert) {
      alerts.add(
        PadlockAlert(
          id: '${lock.id}:tamper',
          lock: lock,
          category: AlertCategory.security,
          severity: AlertSeverity.critical,
          title: 'Tamper alert · ${lock.name}',
          description: lock.tamperReason?.isNotEmpty == true
              ? lock.tamperReason!
              : 'Unusual shackle vibration or cut sensor trigger detected.',
          actionType: AlertActionType.clearTamper,
          actionLabel: 'Dismiss',
        ),
      );
    }

    if (prefs.security && lock.failedAttempts > 0) {
      final isLockout = lock.failedAttempts >= 3;
      alerts.add(
        PadlockAlert(
          id: '${lock.id}:failed-code',
          lock: lock,
          category: AlertCategory.security,
          severity: isLockout ? AlertSeverity.critical : AlertSeverity.warning,
          title:
              '${lock.failedAttempts} failed access ${lock.failedAttempts == 1 ? 'attempt' : 'attempts'} · ${lock.name}',
          description: isLockout
              ? 'Multiple wrong PIN attempts detected — temporary keypad lockout active.'
              : 'Invalid access PIN or credential entered. Check activity history.',
          actionType: AlertActionType.clearFailedAttempts,
          actionLabel: 'Clear',
        ),
      );
    }

    if (prefs.offline && lock.isOffline) {
      alerts.add(
        PadlockAlert(
          id: '${lock.id}:offline',
          lock: lock,
          category: AlertCategory.offline,
          severity: AlertSeverity.critical,
          title: '${lock.name} is offline',
          description:
              'No ${lock.model.protocol} heartbeat (${lock.serial}). Remote toggle & OTA are paused.',
          actionType: AlertActionType.reconnect,
          actionLabel: 'Reconnect',
        ),
      );
    }

    if (prefs.battery && lock.isLowBattery) {
      final depleted = lock.battery <= 10;
      alerts.add(
        PadlockAlert(
          id: '${lock.id}:battery',
          lock: lock,
          category: AlertCategory.battery,
          severity: depleted ? AlertSeverity.critical : AlertSeverity.warning,
          title: depleted
              ? 'Battery critically low (${lock.battery}%) · ${lock.name}'
              : 'Low battery (${lock.battery}%) · ${lock.name}',
          description: depleted
              ? 'Padlock may lose radio link soon. Charge via USB-C or swap cell.'
              : 'Battery is below 20%. Recharge soon (OTA requires at least 20%).',
          actionType: AlertActionType.inspect,
          actionLabel: 'Charge',
        ),
      );
    }

    if (prefs.system && lock.online && lock.signalStrength < -75) {
      final quality = describeSignalQuality(lock.signalStrength);
      alerts.add(
        PadlockAlert(
          id: '${lock.id}:signal',
          lock: lock,
          category: AlertCategory.system,
          severity: AlertSeverity.warning,
          title: 'Weak signal (${lock.signalStrength} dBm · $quality)',
          description:
              '${lock.name} (${lock.zone}) has weak ${lock.model.protocol} reception.',
          actionType: AlertActionType.inspect,
          actionLabel: 'Inspect',
        ),
      );
    }

    if (prefs.system && lock.hasFirmwareUpdate) {
      alerts.add(
        PadlockAlert(
          id: '${lock.id}:firmware',
          lock: lock,
          category: AlertCategory.system,
          severity: AlertSeverity.info,
          title: 'Firmware ${lock.model.latestFirmware} available',
          description:
              '${lock.name} is on ${lock.firmware}. ${lock.model.firmwareChangelog}',
          actionType: AlertActionType.inspect,
          actionLabel: 'Update',
        ),
      );
    }
  }

  alerts.sort((a, b) {
    final sev = a.severity.rank.compareTo(b.severity.rank);
    if (sev != 0) return sev;
    final tA = a.lock.updatedAt?.millisecondsSinceEpoch ?? 0;
    final tB = b.lock.updatedAt?.millisecondsSinceEpoch ?? 0;
    return tB.compareTo(tA);
  });

  return alerts;
}
