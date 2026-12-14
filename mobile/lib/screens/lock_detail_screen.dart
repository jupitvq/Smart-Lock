import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/activity_model.dart';
import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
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
          SnackBar(content: Text(describeFirestoreError(e))),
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
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: IconButton.filledTonal(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Symbols.arrow_back_rounded, size: 20),
          ),
        ),
        title: Text(widget.initialLock?.name ?? 'Lock Control'),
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
              icon: Symbols.home_iot_device_rounded,
              title: 'Lock not found',
              subtitle: 'This smart padlock may have been removed.',
            );
          }

          final updatedFormatted = lock.updatedAt != null
              ? DateFormat.yMMMd().add_jm().format(lock.updatedAt!)
              : 'Just now';

          final heroRingBg = lock.isLocked
              ? (isDark
                  ? SmartHomeColors.lockedDarkBg
                  : SmartHomeColors.lockedLightBg)
              : (isDark
                  ? SmartHomeColors.unlockedDarkBg
                  : SmartHomeColors.unlockedLightBg);
          final heroAccent = lock.isLocked
              ? (isDark
                  ? SmartHomeColors.lockedDarkFg
                  : SmartHomeColors.lockedLightFg)
              : (isDark
                  ? SmartHomeColors.unlockedDarkFg
                  : SmartHomeColors.unlockedLightFg);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              // Flagship Smart Home Hero Control Card
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          color: heroRingBg,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: Icon(
                              lock.isLocked
                                  ? Symbols.lock_rounded
                                  : Symbols.lock_open_right_rounded,
                              key: ValueKey<LockStatus>(lock.status),
                              size: 46,
                              fill: lock.isLocked ? 1 : 0,
                              color: heroAccent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        lock.name,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      StatusBadge(status: lock.status, large: true),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Symbols.schedule_rounded,
                            size: 15,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Updated $updatedFormatted',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton.icon(
                          onPressed:
                              _isToggling ? null : () => _handleToggle(lock),
                          style: FilledButton.styleFrom(
                            backgroundColor: lock.isLocked
                                ? const Color(0xFFD97706)
                                : const Color(0xFF137333),
                            foregroundColor: Colors.white,
                          ),
                          icon: _isToggling
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    strokeCap: StrokeCap.round,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  lock.isLocked
                                      ? Symbols.lock_open_right_rounded
                                      : Symbols.lock_rounded,
                                  fill: lock.isLocked ? 0 : 1,
                                  size: 22,
                                ),
                          label: Text(
                            _isToggling
                                ? (lock.isLocked
                                    ? 'Unlocking Padlock...'
                                    : 'Locking Padlock...')
                                : (lock.isLocked
                                    ? 'Tap to Unlock'
                                    : 'Tap to Lock'),
                            style: const TextStyle(fontSize: 15.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Smart Home Telemetry Row (Battery + Serial/Sync)
              Row(
                children: [
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Battery',
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 10),
                            BatteryIndicator(battery: lock.battery),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Device Serial',
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  Symbols.sensors_rounded,
                                  size: 18,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    lock.serial,
                                    style: textTheme.titleSmall,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Realtime connected',
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (lock.isLowBattery) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? SmartHomeColors.dangerDarkBg
                        : SmartHomeColors.dangerLightBg,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Symbols.battery_alert_rounded,
                        fill: 1,
                        color: isDark
                            ? SmartHomeColors.dangerDarkFg
                            : SmartHomeColors.dangerLightFg,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Battery is below 20%. Replace the battery soon to keep remote control active.',
                          style: textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? SmartHomeColors.dangerDarkFg
                                : SmartHomeColors.dangerLightFg,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 22),

              // Recent Activity Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Symbols.history_rounded,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Recent Activity',
                          style: textTheme.titleMedium,
                        ),
                      ],
                    ),
                    Text(
                      'Latest $_recentLimit',
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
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
                        title: 'Could not load activity',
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
                        icon: Symbols.history_rounded,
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
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: activities.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        indent: 68,
                        endIndent: 16,
                        color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                      ),
                      itemBuilder: (context, index) {
                        final item = activities[index];
                        final isLockedAction = item.action == LockStatus.locked;
                        final isYou = currentUid == item.by;
                        final timeLabel = item.createdAt != null
                            ? DateFormat.MMMd().add_jm().format(item.createdAt!)
                            : 'Just now';

                        final nodeBg = isLockedAction
                            ? (isDark
                                ? SmartHomeColors.lockedDarkBg
                                : SmartHomeColors.lockedLightBg)
                            : (isDark
                                ? SmartHomeColors.unlockedDarkBg
                                : SmartHomeColors.unlockedLightBg);
                        final nodeFg = isLockedAction
                            ? (isDark
                                ? SmartHomeColors.lockedDarkFg
                                : SmartHomeColors.lockedLightFg)
                            : (isDark
                                ? SmartHomeColors.unlockedDarkFg
                                : SmartHomeColors.unlockedLightFg);

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: nodeBg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              isLockedAction
                                  ? Symbols.lock_rounded
                                  : Symbols.lock_open_right_rounded,
                              size: 20,
                              fill: isLockedAction ? 1 : 0,
                              color: nodeFg,
                            ),
                          ),
                          title: Text(
                            isLockedAction
                                ? 'Padlock locked'
                                : 'Padlock unlocked',
                            style: textTheme.titleSmall?.copyWith(fontSize: 14),
                          ),
                          subtitle: Row(
                            children: [
                              if (isYou)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'You',
                                    style: textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      color: colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  item.by,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          trailing: Text(
                            timeLabel,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 11.5,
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
