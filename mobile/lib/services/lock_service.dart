import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/activity_model.dart';
import '../models/automation_model.dart';
import '../models/lock_model.dart';

class LockSnapshotData {
  const LockSnapshotData({
    required this.locks,
    required this.isFromCache,
  });

  final List<SmartLock> locks;
  final bool isFromCache;
}

class LockService {
  LockService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  static const Duration _writeTimeout = Duration(seconds: 25);

  CollectionReference<Map<String, dynamic>> get _locksRef =>
      _firestore.collection('locks');

  Stream<LockSnapshotData> watchLocks() {
    return _locksRef
        .orderBy('name')
        .snapshots(includeMetadataChanges: true)
        .map(
          (snapshot) => LockSnapshotData(
            locks: snapshot.docs.map(SmartLock.fromFirestore).toList(),
            isFromCache: snapshot.metadata.isFromCache,
          ),
        );
  }

  Stream<SmartLock?> watchLock(String lockId) {
    return _locksRef.doc(lockId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return SmartLock.fromFirestore(doc);
    });
  }

  Stream<List<LockActivity>> watchRecentActivities(
    String lockId, {
    int limit = 50,
  }) {
    return _locksRef
        .doc(lockId)
        .collection('activities')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(LockActivity.fromFirestore).toList(),
        );
  }

  /// Atomically updates the padlock status and appends an audit activity entry
  /// in a single Firestore batched write (per spec).
  Future<LockStatus> toggleLockStatus({
    required String lockId,
    required LockStatus currentStatus,
    required String userId,
    ActivityMethod method = ActivityMethod.manual,
    ActivitySource source = ActivitySource.mobile,
    String? actorName,
    String? note,
    int? batteryAtTime,
    int? signalAtTime,
    String? ruleName,
  }) async {
    final nextStatus = currentStatus.toggled;
    final lockRef = _locksRef.doc(lockId);
    final activityRef = lockRef.collection('activities').doc();

    final activityPayload = <String, dynamic>{
      'action': nextStatus.value,
      'by': userId,
      'createdAt': FieldValue.serverTimestamp(),
      'method': method.value,
      'source': source.value,
      if (actorName != null && actorName.isNotEmpty) 'actorName': actorName,
      if (note != null && note.isNotEmpty) 'note': note,
      'batteryAtTime': ?batteryAtTime,
      'signalAtTime': ?signalAtTime,
      if (ruleName != null && ruleName.isNotEmpty) 'ruleName': ruleName,
    };

    final batch = _firestore.batch();
    batch.update(lockRef, {
      'status': nextStatus.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(activityRef, activityPayload);

    try {
      await batch.commit().timeout(_writeTimeout);
      return nextStatus;
    } on TimeoutException {
      throw const LockServiceException(
        'No internet connection or Firebase Emulator did not respond. Please try again.',
        isNetworkError: true,
      );
    } on FirebaseException catch (e) {
      throw _mapWriteError(e);
    }
  }

  /// Executes an automation rule against a padlock and persists trigger telemetry.
  /// For lock/unlock actions, uses a single atomic batched write.
  Future<({bool executed, String summary})> executeAutomationRule({
    required SmartLock lock,
    required LockAutomationRule rule,
    required String userId,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final updatedRules = lock.automations
        .map(
          (r) => r.id == rule.id
              ? r.copyWith(
                  lastTriggeredAt: nowIso,
                  triggerCount: r.triggerCount + 1,
                )
              : r,
        )
        .toList();
    final lockRef = _locksRef.doc(lock.id);
    final description = describeAutomationRule(rule);

    try {
      if (rule.action == AutomationAction.lock ||
          rule.action == AutomationAction.unlock) {
        if (lock.isOffline) {
          return (
            executed: false,
            summary: 'Skipped "${rule.name}" — ${lock.name} is offline.',
          );
        }
        final target = rule.action == AutomationAction.lock
            ? LockStatus.locked
            : LockStatus.unlocked;
        final actRef = lockRef.collection('activities').doc();
        final batch = _firestore.batch();
        batch.update(lockRef, {
          'status': target.value,
          'automations': updatedRules.map((r) => r.toMap()).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        batch.set(actRef, {
          'action': target.value,
          'by': userId,
          'createdAt': FieldValue.serverTimestamp(),
          'method': rule.kind == AutomationKind.schedule
              ? ActivityMethod.schedule.value
              : ActivityMethod.automation.value,
          'source': ActivitySource.automation.value,
          'actorName': rule.name,
          'ruleName': rule.name,
          'note': description,
          'batteryAtTime': lock.battery,
          'signalAtTime': lock.signalStrength,
        });
        await batch.commit().timeout(_writeTimeout);
        return (
          executed: true,
          summary: '"${rule.name}" ${target.value} ${lock.name}.',
        );
      }

      if (rule.action == AutomationAction.armTamper) {
        await lockRef.update({
          'features': lock.features
              .copyWith(
                tamperAlarmEnabled: true,
                autoLockEnabled: true,
                autoLockSeconds: 15,
              )
              .toMap(),
          'automations': updatedRules.map((r) => r.toMap()).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }).timeout(_writeTimeout);
        return (
          executed: true,
          summary:
              '"${rule.name}" armed tamper siren & 15s auto-relock on ${lock.name}.',
        );
      }

      if (rule.action == AutomationAction.rotatePin) {
        final pin = generateGuestOtpPin();
        await lockRef.update({
          'guestPin': pin,
          'automations': updatedRules.map((r) => r.toMap()).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }).timeout(_writeTimeout);
        return (
          executed: true,
          summary: '"${rule.name}" rotated temporary OTP PIN to $pin.',
        );
      }

      await lockRef.update({
        'automations': updatedRules.map((r) => r.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }).timeout(_writeTimeout);
      return (
        executed: true,
        summary: 'High-priority alert dispatched for "${lock.name}" (${rule.name}).',
      );
    } on TimeoutException {
      throw const LockServiceException(
        'No internet connection or Firebase Emulator did not respond.',
        isNetworkError: true,
      );
    } on FirebaseException catch (e) {
      throw _mapWriteError(e);
    }
  }

  Future<int> lockAllUnlocked({
    required List<SmartLock> locks,
    required String userId,
  }) async {
    final unlocked = locks.where((l) => !l.isLocked).toList();
    if (unlocked.isEmpty) return 0;

    final batch = _firestore.batch();
    for (final lock in unlocked) {
      final lockRef = _locksRef.doc(lock.id);
      final actRef = lockRef.collection('activities').doc();
      batch.update(lockRef, {
        'status': LockStatus.locked.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.set(actRef, {
        'action': LockStatus.locked.value,
        'by': userId,
        'createdAt': FieldValue.serverTimestamp(),
        'method': ActivityMethod.automation.value,
        'source': ActivitySource.automation.value,
        'actorName': 'Site Lockdown Scene',
        'note': 'Locked via one-tap Site Lockdown across fleet',
        'batteryAtTime': lock.battery,
        'signalAtTime': lock.signalStrength,
      });
    }

    try {
      await batch.commit().timeout(_writeTimeout);
      return unlocked.length;
    } on TimeoutException {
      throw const LockServiceException(
        'No internet connection or server did not respond.',
        isNetworkError: true,
      );
    } on FirebaseException catch (e) {
      throw _mapWriteError(e);
    }
  }

  Future<String> createLock({
    required String name,
    required String serial,
    required int battery,
    required LockModelType model,
    LockStatus status = LockStatus.locked,
    String zone = 'Unassigned',
    int? signalStrength,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'serial': serial.trim(),
      'status': status.value,
      'battery': battery.clamp(0, 100),
      'model': model.id,
      'zone': zone.trim().isEmpty ? 'Unassigned' : zone.trim(),
      'firmware': model.firmware,
      'signalStrength': signalStrength ?? generateRandomSignalStrength(),
      'online': true,
      'failedAttempts': 0,
      'tamperAlert': false,
      'sharedUsers': const <Map<String, dynamic>>[],
      'automations': const <Map<String, dynamic>>[],
      'features': model.defaultFeatures.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (model.supports(LockCapability.guestPin)) {
      payload['guestPin'] = generateGuestOtpPin();
    }

    try {
      final docRef = await _locksRef.add(payload).timeout(_writeTimeout);
      return docRef.id;
    } on TimeoutException {
      throw const LockServiceException(
        'Connection timed out while pairing padlock. Check Firebase Emulator.',
        isNetworkError: true,
      );
    } on FirebaseException catch (e) {
      throw _mapWriteError(e);
    }
  }

  Future<void> updateLockFeatures({
    required String lockId,
    required LockFeatures features,
    String? guestPin,
  }) async {
    final payload = <String, dynamic>{
      'features': features.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (guestPin != null) {
      payload['guestPin'] = guestPin;
    }

    try {
      await _locksRef.doc(lockId).update(payload).timeout(_writeTimeout);
    } on TimeoutException {
      throw const LockServiceException(
        'No internet connection. Feature change was not saved.',
        isNetworkError: true,
      );
    } on FirebaseException catch (e) {
      throw _mapWriteError(e);
    }
  }

  Future<void> updateLockConfig({
    required String lockId,
    String? name,
    String? zone,
    String? firmware,
    int? battery,
    bool? online,
    int? failedAttempts,
    bool? tamperAlert,
    String? tamperReason,
    List<SharedAccessEntry>? sharedUsers,
    List<LockAutomationRule>? automations,
  }) async {
    final payload = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (name != null) {
      final trimmed = name.trim();
      if (trimmed.isEmpty || trimmed.length > 100) {
        throw const LockServiceException(
          'Padlock name must be between 1 and 100 characters.',
        );
      }
      payload['name'] = trimmed;
    }
    if (zone != null) {
      final trimmed = zone.trim();
      payload['zone'] = trimmed.isEmpty ? 'Unassigned' : trimmed;
    }
    if (firmware != null) {
      payload['firmware'] = firmware.trim();
    }
    if (battery != null) {
      payload['battery'] = battery.clamp(0, 100);
    }
    if (online != null) {
      payload['online'] = online;
    }
    if (failedAttempts != null) {
      payload['failedAttempts'] = failedAttempts < 0 ? 0 : failedAttempts;
    }
    if (tamperAlert != null) {
      payload['tamperAlert'] = tamperAlert;
    }
    if (tamperReason != null) {
      payload['tamperReason'] = tamperReason;
    }
    if (sharedUsers != null) {
      payload['sharedUsers'] = sharedUsers.map((u) => u.toMap()).toList();
    }
    if (automations != null) {
      payload['automations'] = automations.map((r) => r.toMap()).toList();
    }

    try {
      await _locksRef.doc(lockId).update(payload).timeout(_writeTimeout);
    } on TimeoutException {
      throw const LockServiceException(
        'No internet connection. Padlock settings were not saved.',
        isNetworkError: true,
      );
    } on FirebaseException catch (e) {
      throw _mapWriteError(e);
    }
  }

  Future<void> deleteLock(String lockId) async {
    try {
      await _locksRef.doc(lockId).delete().timeout(_writeTimeout);
    } on TimeoutException {
      throw const LockServiceException(
        'No internet connection. Unable to remove padlock.',
        isNetworkError: true,
      );
    } on FirebaseException catch (e) {
      throw _mapWriteError(e);
    }
  }

  LockServiceException _mapWriteError(FirebaseException e) {
    if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
      return const LockServiceException(
        'No internet connection or Firestore is unreachable.',
        isNetworkError: true,
      );
    }
    if (e.code == 'permission-denied') {
      return const LockServiceException(
        'Permission denied. Make sure you are signed in and the data is valid.',
      );
    }
    return LockServiceException(
      e.message ?? 'Failed to update padlock (${e.code}).',
    );
  }
}

class LockServiceException implements Exception {
  const LockServiceException(this.message, {this.isNetworkError = false});

  final String message;
  final bool isNetworkError;

  @override
  String toString() => message;
}

String describeFirestoreError(Object error) {
  if (error is LockServiceException) return error.message;
  if (error is FirebaseException) {
    if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
      return 'No internet connection or Firebase server unreachable. Check your connection and try again.';
    }
    if (error.code == 'permission-denied') {
      return 'Access denied by Firestore security rules. Please sign in again.';
    }
    return error.message ?? 'Database error (${error.code}).';
  }
  return 'Something went wrong while loading data. Please try again.';
}

bool isLikelyNetworkError(Object error) {
  if (error is LockServiceException) return error.isNetworkError;
  if (error is FirebaseException) {
    return error.code == 'unavailable' || error.code == 'deadline-exceeded';
  }
  return false;
}
