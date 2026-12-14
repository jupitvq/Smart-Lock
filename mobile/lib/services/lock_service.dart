import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/activity_model.dart';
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
    int limit = 10,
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
  }) async {
    final nextStatus = currentStatus.toggled;
    final lockRef = _locksRef.doc(lockId);
    final activityRef = lockRef.collection('activities').doc();

    final batch = _firestore.batch();
    batch.update(lockRef, {
      'status': nextStatus.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(activityRef, {
      'action': nextStatus.value,
      'by': userId,
      'createdAt': FieldValue.serverTimestamp(),
    });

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
