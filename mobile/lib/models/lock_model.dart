import 'package:cloud_firestore/cloud_firestore.dart';

const int kLowBatteryThreshold = 20;

enum LockStatus {
  locked,
  unlocked;

  String get value => name;

  String get label => this == LockStatus.locked ? 'Locked' : 'Unlocked';

  LockStatus get toggled =>
      this == LockStatus.locked ? LockStatus.unlocked : LockStatus.locked;

  static LockStatus fromString(String? raw) {
    return raw == 'unlocked' ? LockStatus.unlocked : LockStatus.locked;
  }
}

class SmartLock {
  const SmartLock({
    required this.id,
    required this.name,
    required this.serial,
    required this.status,
    required this.battery,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String serial;
  final LockStatus status;
  final int battery;
  final DateTime? updatedAt;

  bool get isLocked => status == LockStatus.locked;
  bool get isLowBattery => battery < kLowBatteryThreshold;

  factory SmartLock.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawBattery = data['battery'];
    final batteryValue = rawBattery is num ? rawBattery.round() : 0;
    final rawTimestamp = data['updatedAt'];

    return SmartLock(
      id: doc.id,
      name: (data['name'] as String?) ?? 'Unnamed Lock',
      serial: (data['serial'] as String?) ?? '',
      status: LockStatus.fromString(data['status'] as String?),
      battery: batteryValue.clamp(0, 100),
      updatedAt: rawTimestamp is Timestamp ? rawTimestamp.toDate() : null,
    );
  }
}
