import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/activity_model.dart';
import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../widgets/battery_indicator.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';

class LockDetailScreen extends StatefulWidget {
  const LockDetailScreen({
    super.key,
    required this.lockId,
    this.initialLock,
    required this.authService,
    required this.lockService,
  });

  final String lockId;
  final SmartLock? initialLock;
  final AuthService authService;
  final LockService lockService;

  @override
  State<LockDetailScreen> createState() => _LockDetailScreenState();
}

class _LockDetailScreenState extends State<LockDetailScreen> {
  static const int _recentLimit = 10;

  late Stream<SmartLock?> _lockStream;
  late Stream<List<LockActivity>> _activitiesStream;
  bool _isToggling = false;

  @override
  void initState() {
    super.initState();
    _initStreams();
  }

  void _initStreams() {
    _lockStream = widget.lockService.watchLock(widget.lockId);
    _activitiesStream = widget.lockService.watchRecentActivities(
      widget.lockId,
      limit: _recentLimit,
    );
  }

  void _retry() {
    setState(_initStreams);
  }

  Future<void> _handleToggle(SmartLock lock) async {
    final user = widget.authService.currentUser;
    if (user == null || _isToggling) return;

    setState(() => _isToggling = true);
    try {
      await widget.lockService.toggleLockStatus(
        lockId: lock.id,
        currentStatus: lock.status,
        userId: user.uid,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(describeFirestoreError(e)),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isToggling = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initialLock?.name ?? 'Lock Details',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: StreamBuilder<SmartLock?>(
        stream: _lockStream,
        initialData: widget.initialLock,
        builder: (context, lockSnapshot) {
          if (lockSnapshot.hasError) {
            final err = lockSnapshot.error!;
            return ErrorStateView(
              title: isLikelyNetworkError(err)
                  ? 'No internet connection'
                  : 'Failed to load lock',
              message: describeFirestoreError(err),
              isNetworkError: isLikelyNetworkError(err),
              onRetry: _retry,
            );
          }

          if (lockSnapshot.connectionState == ConnectionState.waiting &&
              !lockSnapshot.hasData) {
            return const LoadingStateView(message: 'Loading lock details...');
          }

          final lock = lockSnapshot.data;
          if (lock == null) {
            return const EmptyStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Lock not found',
              subtitle: 'This smart lock may have been deleted.',
            );
          }

          final colorScheme = Theme.of(context).colorScheme;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final updatedFormatted = lock.updatedAt != null
              ? DateFormat.yMMMd().add_jm().format(lock.updatedAt!)
              : 'Just now';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Overview Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lock.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Serial: ${lock.serial}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        fontFamily: 'monospace',
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(status: lock.status, large: true),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Last updated $updatedFormatted',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'BATTERY LEVEL',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                      ),
                      const SizedBox(height: 8),
                      BatteryIndicator(battery: lock.battery),
                      if (lock.isLowBattery) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF7F1D1D).withValues(alpha: 0.4)
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFFDC2626)
                                      .withValues(alpha: 0.5)
                                  : const Color(0xFFFECACA),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: isDark
                                    ? const Color(0xFFFCA5A5)
                                    : const Color(0xFFB91C1C),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Battery is under 20%. Replace the battery soon to avoid lockout.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? const Color(0xFFFCA5A5)
                                        : const Color(0xFFB91C1C),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed:
                              _isToggling ? null : () => _handleToggle(lock),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            backgroundColor: lock.isLocked
                                ? const Color(0xFFD97706)
                                : const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: _isToggling
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  lock.isLocked
                                      ? Icons.lock_open_rounded
                                      : Icons.lock_rounded,
                                ),
                          label: Text(
                            _isToggling
                                ? (lock.isLocked ? 'Unlocking...' : 'Locking...')
                                : (lock.isLocked
                                    ? 'Unlock Padlock'
                                    : 'Lock Padlock'),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Recent Activity Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent Activity',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Latest $_recentLimit events',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Recent Activity Stream
              StreamBuilder<List<LockActivity>>(
                stream: _activitiesStream,
                builder: (context, actSnapshot) {
                  if (actSnapshot.hasError) {
                    final err = actSnapshot.error!;
                    return Card(
                      child: ErrorStateView(
                        title: 'Could not load activities',
                        message: describeFirestoreError(err),
                        isNetworkError: isLikelyNetworkError(err),
                        onRetry: _retry,
                      ),
                    );
                  }

                  if (actSnapshot.connectionState == ConnectionState.waiting &&
                      !actSnapshot.hasData) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: LoadingStateView(
                          message: 'Loading recent activity...',
                        ),
                      ),
                    );
                  }

                  final activities = actSnapshot.data ?? <LockActivity>[];
                  if (activities.isEmpty) {
                    return const Card(
                      child: EmptyStateView(
                        icon: Icons.history_rounded,
                        title: 'No activity yet',
                        subtitle:
                            'Lock or unlock this padlock to record its first event.',
                      ),
                    );
                  }

                  final currentUid = widget.authService.currentUser?.uid;

                  return Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: activities.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = activities[index];
                        final isLockedAction = item.action == LockStatus.locked;
                        final isYou = currentUid == item.by;
                        final timeLabel = item.createdAt != null
                            ? DateFormat.MMMd().add_jm().format(item.createdAt!)
                            : 'Just now';

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isLockedAction
                                ? const Color(0xFF10B981)
                                    .withValues(alpha: 0.15)
                                : const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.15),
                            child: Icon(
                              isLockedAction
                                  ? Icons.lock_rounded
                                  : Icons.lock_open_rounded,
                              size: 18,
                              color: isLockedAction
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFD97706),
                            ),
                          ),
                          title: Text(
                            isLockedAction
                                ? 'Padlock locked'
                                : 'Padlock unlocked',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            isYou ? 'By you (${item.by})' : 'By ${item.by}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                            ),
                          ),
                          trailing: Text(
                            timeLabel,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
