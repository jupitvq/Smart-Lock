import 'package:cloud_firestore/cloud_firestore.dart';

import 'lock_model.dart';

class LockActivity {
  const LockActivity({
    required this.id,
    required this.action,
    required this.by,
    required this.createdAt,
  });

  final String id;
  final LockStatus action;
  final String by;
  final DateTime? createdAt;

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
    );
  }
}
