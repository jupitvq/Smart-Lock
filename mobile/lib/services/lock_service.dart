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

  /// Atomically updates the lock status and appends an audit activity entry
  /// in a single Firestore batched write.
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
      await batch.commit().timeout(const Duration(seconds: 12));
      return nextStatus;
    } on TimeoutException {
      throw const LockServiceException(
        'No internet connection or server did not respond. Please try again.',
        isNetworkError: true,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        throw const LockServiceException(
          'No internet connection or Firestore is unreachable.',
          isNetworkError: true,
        );
      }
      if (e.code == 'permission-denied') {
        throw const LockServiceException(
          'Permission denied. Make sure you are signed in and the update is valid.',
        );
      }
      throw LockServiceException(
        e.message ?? 'Failed to update lock (${e.code}).',
      );
    }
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
