import 'package:cloud_firestore/cloud_firestore.dart';

import 'lock_model.dart';

enum ActivityMethod {
  manual('manual', 'Manual'),
  schedule('schedule', 'Schedule'),
  automation('automation', 'IF-THEN Rule'),
  uwb('uwb', 'UWB Hands-Free'),
  biometric('biometric', 'Touch ID'),
  nfc('nfc', 'NFC Badge'),
  pin('pin', 'Guest PIN');

  const ActivityMethod(this.value, this.label);

  final String value;
  final String label;

  bool get isAutomated => this == schedule || this == automation;
  bool get isHardware =>
      this == uwb || this == biometric || this == nfc || this == pin;

  static ActivityMethod fromString(String? raw) {
    for (final m in ActivityMethod.values) {
      if (m.value == raw) return m;
    }
    return ActivityMethod.manual;
  }
}

enum ActivitySource {
  web('web', 'Web Console'),
  mobile('mobile', 'Mobile App'),
  padlock('padlock', 'Padlock HW'),
  automation('automation', 'Automation');

  const ActivitySource(this.value, this.label);

  final String value;
  final String label;

  static ActivitySource fromString(String? raw) {
    for (final s in ActivitySource.values) {
      if (s.value == raw) return s;
    }
    return ActivitySource.mobile;
  }
}

enum ActivitySortOrder {
  newestFirst('Newest first'),
  oldestFirst('Oldest first'),
  lockedFirst('Locked first'),
  unlockedFirst('Unlocked first'),
  methodAsc('Method (A–Z)'),
  actorAsc('Actor (A–Z)');

  const ActivitySortOrder(this.label);
  final String label;
}

class LockActivity {
  const LockActivity({
    required this.id,
    required this.action,
    required this.by,
    required this.createdAt,
    this.method = ActivityMethod.manual,
    this.source = ActivitySource.mobile,
    this.actorName,
    this.note,
    this.batteryAtTime,
    this.signalAtTime,
    this.ruleName,
  });

  final String id;
  final LockStatus action;
  final String by;
  final DateTime? createdAt;
  final ActivityMethod method;
  final ActivitySource source;
  final String? actorName;
  final String? note;
  final int? batteryAtTime;
  final int? signalAtTime;
  final String? ruleName;

  String displayActor({String? currentUid}) {
    if (actorName != null && actorName!.trim().isNotEmpty) {
      return actorName!.trim();
    }
    if (currentUid != null && currentUid == by) return 'You';
    return by;
  }

  factory LockActivity.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawTimestamp = data['createdAt'];

    return LockActivity(
      id: doc.id,
      action: LockStatus.fromString(data['action'] as String?),
      by: (data['by'] as String?) ?? 'unknown',
      createdAt: rawTimestamp is Timestamp ? rawTimestamp.toDate() : null,
      method: ActivityMethod.fromString(data['method'] as String?),
      source: ActivitySource.fromString(data['source'] as String?),
      actorName: data['actorName'] as String?,
      note: data['note'] as String?,
      batteryAtTime: (data['batteryAtTime'] as num?)?.round(),
      signalAtTime: (data['signalAtTime'] as num?)?.round(),
      ruleName: data['ruleName'] as String?,
    );
  }
}

List<LockActivity> filterActivitiesByDateRange(
  List<LockActivity> items,
  DateTime startDate,
  DateTime endDate,
) {
  final start = DateTime(startDate.year, startDate.month, startDate.day);
  final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);
  return items.where((item) {
    final t = item.createdAt;
    if (t == null) return false;
    return !t.isBefore(start) && !t.isAfter(end);
  }).toList();
}

List<LockActivity> sortActivities(
  List<LockActivity> items,
  ActivitySortOrder order, {
  String? currentUid,
}) {
  final list = List<LockActivity>.from(items);
  int compareTime(LockActivity a, LockActivity b) {
    final ta = a.createdAt?.millisecondsSinceEpoch ?? 0;
    final tb = b.createdAt?.millisecondsSinceEpoch ?? 0;
    return tb.compareTo(ta);
  }

  switch (order) {
    case ActivitySortOrder.newestFirst:
      list.sort(compareTime);
    case ActivitySortOrder.oldestFirst:
      list.sort((a, b) => compareTime(b, a));
    case ActivitySortOrder.lockedFirst:
      list.sort((a, b) {
        final cmp = (a.action == LockStatus.locked ? 0 : 1)
            .compareTo(b.action == LockStatus.locked ? 0 : 1);
        return cmp != 0 ? cmp : compareTime(a, b);
      });
    case ActivitySortOrder.unlockedFirst:
      list.sort((a, b) {
        final cmp = (a.action == LockStatus.unlocked ? 0 : 1)
            .compareTo(b.action == LockStatus.unlocked ? 0 : 1);
        return cmp != 0 ? cmp : compareTime(a, b);
      });
    case ActivitySortOrder.methodAsc:
      list.sort((a, b) {
        final cmp = a.method.label.compareTo(b.method.label);
        return cmp != 0 ? cmp : compareTime(a, b);
      });
    case ActivitySortOrder.actorAsc:
      list.sort((a, b) {
        final cmp = a
            .displayActor(currentUid: currentUid)
            .toLowerCase()
            .compareTo(b.displayActor(currentUid: currentUid).toLowerCase());
        return cmp != 0 ? cmp : compareTime(a, b);
      });
  }
  return list;
}
