import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/alert_model.dart';
import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/skeleton_views.dart';
import '../widgets/state_views.dart';
import 'lock_detail_screen.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({
    super.key,
    required this.authService,
    required this.lockService,
    required this.snapshot,
    required this.alertPrefs,
    required this.readNotifications,
    required this.onRetry,
  });

  final AuthService authService;
  final LockService lockService;
  final AsyncSnapshot<LockSnapshotData> snapshot;
  final AlertPreferencesController alertPrefs;
  final ReadNotificationsController readNotifications;
  final VoidCallback onRetry;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  // 'all' | 'unread' | 'security' | 'offline' | 'battery' | 'system'
  String _selectedFilter = 'all';
  String? _busyAlertId;
  bool _simulating = false;

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 2), content: Text(msg)),
    );
  }

  Future<void> _handleAction(PadlockAlert alert) async {
    widget.readNotifications.markRead(alert.id);

    if (alert.actionType == AlertActionType.inspect) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LockDetailScreen(
            lockId: alert.lock.id,
            initialLock: alert.lock,
            authService: widget.authService,
            lockService: widget.lockService,
          ),
        ),
      );
      return;
    }

    if (_busyAlertId != null) return;
    setState(() => _busyAlertId = alert.id);
    try {
      if (alert.actionType == AlertActionType.clearFailedAttempts) {
        await widget.lockService.updateLockConfig(
          lockId: alert.lock.id,
          failedAttempts: 0,
        );
        _toast('Cleared failed PIN alert on "${alert.lock.name}"');
      } else if (alert.actionType == AlertActionType.clearTamper) {
        await widget.lockService.updateLockConfig(
          lockId: alert.lock.id,
          tamperAlert: false,
          tamperReason: '',
        );
        _toast('Dismissed tamper alert on "${alert.lock.name}"');
      } else if (alert.actionType == AlertActionType.reconnect) {
        await Future<void>.delayed(const Duration(milliseconds: 550));
        await widget.lockService.updateLockConfig(
          lockId: alert.lock.id,
          online: true,
        );
        _toast('"${alert.lock.name}" reconnected');
      }
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _busyAlertId = null);
    }
  }

  Future<void> _simulateIncident(List<SmartLock> locks, String kind) async {
    if (_simulating || locks.isEmpty) return;
    setState(() => _simulating = true);
    try {
      if (kind == 'wrong-pin') {
        final target = locks.firstWhere(
          (l) => l.online && l.failedAttempts == 0,
          orElse: () => locks.first,
        );
        final next = target.failedAttempts + 3;
        await widget.lockService.updateLockConfig(
          lockId: target.id,
          failedAttempts: next,
        );
        _toast('Simulated $next failed PIN attempts on "${target.name}"');
      } else if (kind == 'tamper') {
        final target = locks.firstWhere(
          (l) => !l.tamperAlert,
          orElse: () => locks.first,
        );
        await widget.lockService.updateLockConfig(
          lockId: target.id,
          tamperAlert: true,
          tamperReason: 'Simulated shackle shock detected (4.1G)',
        );
        _toast('Simulated tamper shock on "${target.name}"');
      } else {
        final target = locks.firstWhere(
          (l) => l.online,
          orElse: () => locks.first,
        );
        await widget.lockService.updateLockConfig(
          lockId: target.id,
          online: false,
        );
        _toast('Simulated "${target.name}" going offline');
      }
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _simulating = false);
    }
  }

  IconData _iconFor(PadlockAlert alert) {
    if (alert.id.endsWith(':tamper')) return Symbols.crisis_alert_rounded;
    if (alert.id.endsWith(':failed-code')) return Symbols.pin_rounded;
    if (alert.category == AlertCategory.offline) return Symbols.wifi_off_rounded;
    if (alert.category == AlertCategory.battery) {
      return Symbols.battery_alert_rounded;
    }
    if (alert.id.endsWith(':signal')) {
      return Symbols.signal_cellular_connected_no_internet_0_bar_rounded;
    }
    return Symbols.system_update_alt_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;
    final accent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;

    if (snapshot.hasError) {
      return ErrorStateView(
        title: 'Notifications unavailable',
        message: describeFirestoreError(snapshot.error!),
        isNetworkError: isLikelyNetworkError(snapshot.error!),
        onRetry: widget.onRetry,
      );
    }
    if (!snapshot.hasData) {
      return const NotificationsSkeleton();
    }

    final locks = snapshot.data!.locks;

    return ValueListenableBuilder<AlertPreferences>(
      valueListenable: widget.alertPrefs,
      builder: (context, prefs, _) {
        return ValueListenableBuilder<Set<String>>(
          valueListenable: widget.readNotifications,
          builder: (context, readIds, _) {
            final allAlerts = buildPadlockAlerts(locks, prefs: prefs);
            final unreadCount =
                allAlerts.where((a) => !readIds.contains(a.id)).length;
            final secCount = allAlerts
                .where((a) => a.category == AlertCategory.security)
                .length;
            final offCount = allAlerts
                .where((a) => a.category == AlertCategory.offline)
                .length;
            final batCount = allAlerts
                .where((a) => a.category == AlertCategory.battery)
                .length;
            final sysCount = allAlerts
                .where((a) => a.category == AlertCategory.system)
                .length;

            final visible = switch (_selectedFilter) {
              'unread' =>
                allAlerts.where((a) => !readIds.contains(a.id)).toList(),
              'security' => allAlerts
                  .where((a) => a.category == AlertCategory.security)
                  .toList(),
              'offline' => allAlerts
                  .where((a) => a.category == AlertCategory.offline)
                  .toList(),
              'battery' => allAlerts
                  .where((a) => a.category == AlertCategory.battery)
                  .toList(),
              'system' => allAlerts
                  .where((a) => a.category == AlertCategory.system)
                  .toList(),
              _ => allAlerts,
            };

            final chips = <({String id, String label})>[
              (id: 'all', label: 'All (${allAlerts.length})'),
              (id: 'unread', label: 'Unread ($unreadCount)'),
              (id: 'security', label: 'Security ($secCount)'),
              (id: 'offline', label: 'Offline ($offCount)'),
              (id: 'battery', label: 'Battery ($batCount)'),
              (id: 'system', label: 'System ($sysCount)'),
            ];

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                // Header row: unread summary + Mark all read
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      unreadCount > 0
                          ? '$unreadCount unread ${unreadCount == 1 ? 'notification' : 'notifications'}'
                          : 'All notifications read',
                      style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                    ),
                    if (unreadCount > 0)
                      TextButton.icon(
                        onPressed: () {
                          widget.readNotifications
                              .markAllRead(allAlerts.map((a) => a.id));
                          _toast('Marked all notifications as read');
                        },
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Symbols.done_all_rounded, size: 17),
                        label: const Text(
                          'Mark all read',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                // Quick simulate incident bar
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? SmartHomeColors.darkCard
                        : SmartHomeColors.lightSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Simulate live incident',
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 11.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: (_simulating || locks.isEmpty)
                                ? null
                                : () => _simulateIncident(locks, 'wrong-pin'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            icon: const Icon(Symbols.pin_rounded, size: 15),
                            label: const Text('Wrong PIN',
                                style: TextStyle(fontSize: 12)),
                          ),
                          OutlinedButton.icon(
                            onPressed: (_simulating || locks.isEmpty)
                                ? null
                                : () => _simulateIncident(locks, 'tamper'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            icon: const Icon(Symbols.crisis_alert_rounded,
                                size: 15),
                            label: const Text('Tamper',
                                style: TextStyle(fontSize: 12)),
                          ),
                          OutlinedButton.icon(
                            onPressed: (_simulating || locks.isEmpty)
                                ? null
                                : () => _simulateIncident(locks, 'offline'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            icon:
                                const Icon(Symbols.wifi_off_rounded, size: 15),
                            label: const Text('Offline',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Filter chips
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: chips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final item = chips[index];
                      final selected = _selectedFilter == item.id;
                      return InkWell(
                        onTap: () => setState(() => _selectedFilter = item.id),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: selected
                                ? accent
                                : (isDark
                                    ? SmartHomeColors.darkCard
                                    : SmartHomeColors.lightSurface),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  selected ? Colors.transparent : borderColor,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              item.label,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: selected
                                    ? (isDark
                                        ? const Color(0xFF0F1117)
                                        : Colors.white)
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),

                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: EmptyStateView(
                      icon: Symbols.mark_email_read_rounded,
                      title: _selectedFilter == 'unread'
                          ? 'You\'re all caught up'
                          : 'All clear',
                      subtitle: _selectedFilter == 'unread'
                          ? 'No unread notifications right now.'
                          : 'No active alerts in this category. Tap any test button above to simulate a live incident.',
                    ),
                  )
                else
                  ...visible.map((alert) {
                    final isRead = readIds.contains(alert.id);
                    final Color sevColor = switch (alert.severity) {
                      AlertSeverity.critical => isDark
                          ? SmartHomeColors.dangerDarkFg
                          : SmartHomeColors.dangerLightFg,
                      AlertSeverity.warning => isDark
                          ? SmartHomeColors.unlockedDarkFg
                          : SmartHomeColors.unlockedLightFg,
                      AlertSeverity.info => accent,
                    };
                    final Color sevBg = switch (alert.severity) {
                      AlertSeverity.critical => isDark
                          ? SmartHomeColors.dangerDarkBg
                          : SmartHomeColors.dangerLightBg,
                      AlertSeverity.warning => isDark
                          ? SmartHomeColors.unlockedDarkBg
                          : SmartHomeColors.unlockedLightBg,
                      AlertSeverity.info => isDark
                          ? SmartHomeColors.lockedTileDarkBg
                          : SmartHomeColors.lockedTileLightBg,
                    };

                    final isBusy = _busyAlertId == alert.id;
                    final timeLabel = alert.lock.updatedAt != null
                        ? DateFormat.MMMd()
                            .add_jm()
                            .format(alert.lock.updatedAt!)
                        : 'Just now';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Opacity(
                        opacity: isRead ? 0.78 : 1.0,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isRead
                                ? (isDark
                                    ? SmartHomeColors.darkCard
                                    : SmartHomeColors.lightSurface)
                                : (isDark
                                    ? SmartHomeColors.lockedTileDarkBg
                                    : SmartHomeColors.lockedTileLightBg),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: !isRead &&
                                      alert.severity == AlertSeverity.critical
                                  ? sevColor.withValues(alpha: 0.5)
                                  : !isRead
                                      ? (isDark
                                          ? SmartHomeColors.lockedTileDarkBorder
                                          : SmartHomeColors
                                              .lockedTileLightBorder)
                                      : borderColor,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              widget.readNotifications.markRead(alert.id);
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => LockDetailScreen(
                                    lockId: alert.lock.id,
                                    initialLock: alert.lock,
                                    authService: widget.authService,
                                    lockService: widget.lockService,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: sevBg,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          _iconFor(alert),
                                          size: 19,
                                          fill: 1,
                                          color: sevColor,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                if (!isRead)
                                                  Container(
                                                    width: 7,
                                                    height: 7,
                                                    margin:
                                                        const EdgeInsets.only(
                                                      right: 6,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: sevColor,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                Expanded(
                                                  child: Text(
                                                    alert.title,
                                                    style: textTheme.titleSmall
                                                        ?.copyWith(
                                                      fontSize: 13.5,
                                                      fontWeight: isRead
                                                          ? FontWeight.w500
                                                          : FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              alert.description,
                                              style:
                                                  textTheme.bodySmall?.copyWith(
                                                fontSize: 11.5,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${alert.lock.serial} · ${alert.lock.zone} · $timeLabel',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodySmall?.copyWith(
                                            fontSize: 10.5,
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => widget
                                            .readNotifications
                                            .toggleRead(alert.id),
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                        ),
                                        child: Text(
                                          isRead ? 'Unread' : 'Mark read',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      SizedBox(
                                        height: 30,
                                        child: alert.actionType ==
                                                AlertActionType.inspect
                                            ? OutlinedButton(
                                                onPressed: () =>
                                                    _handleAction(alert),
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                  ),
                                                  textStyle: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                child: Text(alert.actionLabel),
                                              )
                                            : FilledButton.tonal(
                                                onPressed: isBusy
                                                    ? null
                                                    : () =>
                                                        _handleAction(alert),
                                                style: FilledButton.styleFrom(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                  ),
                                                  textStyle: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                child: isBusy
                                                    ? const SizedBox(
                                                        width: 13,
                                                        height: 13,
                                                        child:
                                                            CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                      )
                                                    : Text(alert.actionLabel),
                                              ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        );
      },
    );
  }
}
