import 'dart:async';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/skeleton_views.dart';
import '../widgets/state_views.dart';
import 'lock_detail_screen.dart';

class LockListScreen extends StatefulWidget {
  const LockListScreen({
    super.key,
    required this.authService,
    required this.lockService,
    required this.snapshot,
    required this.initialTimedOut,
    required this.onRetry,
    this.onOpenAutoPair,
  });

  final AuthService authService;
  final LockService lockService;
  final AsyncSnapshot<LockSnapshotData> snapshot;
  final bool initialTimedOut;
  final VoidCallback onRetry;
  final VoidCallback? onOpenAutoPair;

  @override
  State<LockListScreen> createState() => _LockListScreenState();
}

class _LockListScreenState extends State<LockListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _togglingIds = <String>{};
  final Map<String, DateTime> _cooldownUntil = <String, DateTime>{};

  Timer? _cooldownTicker;
  bool _lockingAll = false;
  String _searchQuery = '';
  String _selectedZone = 'All';

  int _cooldownSecondsFor(String lockId) {
    final end = _cooldownUntil[lockId];
    if (end == null) return 0;
    final diff = end.difference(DateTime.now()).inMilliseconds;
    if (diff <= 0) return 0;
    return (diff / 1000).ceil();
  }

  void _startCooldown(String lockId, {int seconds = 4}) {
    _cooldownUntil[lockId] = DateTime.now().add(Duration(seconds: seconds));
    _cooldownTicker?.cancel();
    _cooldownTicker = Timer.periodic(const Duration(milliseconds: 250), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final now = DateTime.now();
      _cooldownUntil.removeWhere((_, end) => !end.isAfter(now));
      setState(() {});
      if (_cooldownUntil.isEmpty) {
        t.cancel();
      }
    });
  }

  @override
  void dispose() {
    _cooldownTicker?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleToggleLock(SmartLock lock) async {
    final user = widget.authService.currentUser;
    if (user == null || _togglingIds.contains(lock.id)) return;
    if (lock.isOffline) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('${lock.name} is offline — reconnect first'),
        ),
      );
      return;
    }
    final cd = _cooldownSecondsFor(lock.id);
    if (cd > 0) return;

    setState(() => _togglingIds.add(lock.id));
    try {
      final actor = user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (user.email ?? 'Operator');
      final next = await widget.lockService.toggleLockStatus(
        lockId: lock.id,
        currentStatus: lock.status,
        userId: user.uid,
        actorName: actor,
        note: 'Quick toggle from Mobile Padlock List',
        batteryAtTime: lock.battery,
        signalAtTime: lock.signalStrength,
      );
      _startCooldown(lock.id, seconds: 4);
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              '${lock.name} ${next == LockStatus.locked ? 'locked' : 'unlocked'}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeFirestoreError(e))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _togglingIds.remove(lock.id));
      }
    }
  }

  Future<void> _handleLockAll(List<SmartLock> locks) async {
    final user = widget.authService.currentUser;
    if (user == null || _lockingAll) return;

    setState(() => _lockingAll = true);
    try {
      final count = await widget.lockService.lockAllUnlocked(
        locks: locks,
        userId: user.uid,
      );
      if (mounted && count > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Locked $count ${count == 1 ? 'padlock' : 'padlocks'}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeFirestoreError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _lockingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final snapshot = widget.snapshot;

    if (snapshot.hasError) {
      final err = snapshot.error!;
      return ErrorStateView(
        title: isLikelyNetworkError(err)
            ? 'No internet connection'
            : 'Failed to load padlocks',
        message: describeFirestoreError(err),
        isNetworkError: isLikelyNetworkError(err),
        onRetry: widget.onRetry,
      );
    }

    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      if (widget.initialTimedOut) {
        return ErrorStateView(
          title: 'Unable to reach Firebase',
          message:
              'Check your internet connection or verify that the Firebase Emulator Suite is running.',
          isNetworkError: true,
          onRetry: widget.onRetry,
        );
      }
      return const PadlockListSkeleton();
    }

    final data = snapshot.data!;
    final allLocks = data.locks;

    if (data.isFromCache && allLocks.isEmpty && widget.initialTimedOut) {
      return ErrorStateView(
        title: 'No internet connection',
        message:
            'Cannot sync your padlocks while offline. Reconnect and tap Try Again.',
        isNetworkError: true,
        onRetry: widget.onRetry,
      );
    }

    if (allLocks.isEmpty) {
      return EmptyStateView(
        icon: Symbols.lock_rounded,
        title: 'No smart padlocks paired',
        subtitle:
            'Use Pair to discover nearby BLE, UWB & Matter smart padlocks.',
        actionLabel: 'Pair Padlock',
        onAction: widget.onOpenAutoPair ?? widget.onRetry,
      );
    }

    final fwUpdateLocks =
        allLocks.where((lock) => lock.hasFirmwareUpdate).toList();

    final zones = <String>[
      'All',
      'Low battery',
      if (fwUpdateLocks.isNotEmpty) 'FW updates',
      ...{for (final l in allLocks) l.zone},
    ];
    final effectiveZone =
        zones.contains(_selectedZone) ? _selectedZone : 'All';

    final lockedCount = allLocks.where((l) => l.isLocked).length;
    final unlockedCount = allLocks.length - lockedCount;
    final lowBatteryLocks =
        allLocks.where((lock) => lock.isLowBattery).toList();
    final avgBattery =
        (allLocks.map((l) => l.battery).reduce((a, b) => a + b) /
                allLocks.length)
            .round();

    final q = _searchQuery.trim().toLowerCase();
    final filteredLocks = allLocks.where((lock) {
      if (effectiveZone == 'Low battery' && !lock.isLowBattery) {
        return false;
      } else if (effectiveZone == 'FW updates' && !lock.hasFirmwareUpdate) {
        return false;
      } else if (effectiveZone != 'All' &&
          effectiveZone != 'Low battery' &&
          effectiveZone != 'FW updates' &&
          lock.zone != effectiveZone) {
        return false;
      }
      if (q.isEmpty) return true;
      return lock.name.toLowerCase().contains(q) ||
          lock.serial.toLowerCase().contains(q) ||
          lock.model.displayName.toLowerCase().contains(q) ||
          lock.zone.toLowerCase().contains(q);
    }).toList();

    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;
    final activeAccent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;

    return RefreshIndicator(
      onRefresh: () async => widget.onRetry(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 580;
          final gridDelegate = isWide
              ? const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 245,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 140,
                )
              : const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 140,
                );

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _CompactFleetSummaryBar(
                      total: allLocks.length,
                      locked: lockedCount,
                      unlocked: unlockedCount,
                      avgBattery: avgBattery,
                      lockingAll: _lockingAll,
                      onLockAll: () => _handleLockAll(allLocks),
                    ),
                    const SizedBox(height: 10),

                    if (data.isFromCache) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.tertiaryContainer
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Symbols.cloud_off_rounded,
                              size: 16,
                              color: colorScheme.onTertiaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Offline — showing cached padlocks',
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: colorScheme.onTertiaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (lowBatteryLocks.isNotEmpty) ...[
                      _LowBatteryAlertStrip(lowBatteryLocks: lowBatteryLocks),
                      const SizedBox(height: 10),
                    ],

                    if (fwUpdateLocks.isNotEmpty) ...[
                      _FirmwareUpdateNoticeStrip(
                        count: fwUpdateLocks.length,
                        active: effectiveZone == 'FW updates',
                        onTap: () => setState(() {
                          _selectedZone = effectiveZone == 'FW updates'
                              ? 'All'
                              : 'FW updates';
                        }),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Search field
                    SizedBox(
                      height: 44,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: textTheme.bodyMedium?.copyWith(fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: 'Search name, serial, zone, or model',
                          hintStyle: textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          prefixIcon: const Icon(
                            Symbols.search_rounded,
                            size: 19,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  icon: const Icon(
                                    Symbols.close_rounded,
                                    size: 17,
                                  ),
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Cohesive Zone Filter Chips
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: zones.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final zone = zones[index];
                          final selected = zone == effectiveZone;
                          final isLowChip = zone == 'Low battery';

                          final chipBg = selected
                              ? (isLowChip
                                  ? (isDark
                                      ? SmartHomeColors.dangerDarkFg
                                      : SmartHomeColors.dangerLightFg)
                                  : activeAccent)
                              : (isDark
                                  ? SmartHomeColors.darkCard
                                  : SmartHomeColors.lightSurface);
                          final chipFg = selected
                              ? (isDark
                                  ? const Color(0xFF0F1117)
                                  : Colors.white)
                              : colorScheme.onSurfaceVariant;

                          return InkWell(
                            onTap: () => setState(() => _selectedZone = zone),
                            borderRadius: BorderRadius.circular(10),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: chipBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? Colors.transparent
                                      : borderColor,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  zone,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: chipFg,
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Devices',
                          style: textTheme.titleSmall?.copyWith(fontSize: 14),
                        ),
                        Text(
                          '${filteredLocks.length} of ${allLocks.length}',
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ]),
                ),
              ),

              if (filteredLocks.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    child: EmptyStateView(
                      icon: Symbols.search_off_rounded,
                      title: 'No matching padlocks',
                      subtitle: 'Try another zone filter or search term.',
                      actionLabel: 'Reset Filter',
                      onAction: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _selectedZone = 'All';
                        });
                      },
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverGrid(
                    gridDelegate: gridDelegate,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final lock = filteredLocks[index];
                        return _CompactPadlockTile(
                          lock: lock,
                          isToggling: _togglingIds.contains(lock.id),
                          cooldownSeconds: _cooldownSecondsFor(lock.id),
                          onToggle: () => _handleToggleLock(lock),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => LockDetailScreen(
                                  lockId: lock.id,
                                  initialLock: lock,
                                  authService: widget.authService,
                                  lockService: widget.lockService,
                                ),
                              ),
                            );
                          },
                        );
                      },
                      childCount: filteredLocks.length,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CompactFleetSummaryBar extends StatelessWidget {
  const _CompactFleetSummaryBar({
    required this.total,
    required this.locked,
    required this.unlocked,
    required this.avgBattery,
    required this.lockingAll,
    required this.onLockAll,
  });

  final int total;
  final int locked;
  final int unlocked;
  final int avgBattery;
  final bool lockingAll;
  final VoidCallback onLockAll;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final allSecured = unlocked == 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? SmartHomeColors.darkCard : SmartHomeColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: allSecured
                  ? (isDark
                      ? SmartHomeColors.lockedDarkFg
                      : SmartHomeColors.lockedLightFg)
                  : (isDark
                      ? SmartHomeColors.unlockedDarkFg
                      : SmartHomeColors.unlockedLightFg),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  allSecured
                      ? 'All $total padlocks locked'
                      : '$unlocked of $total padlocks open',
                  style: textTheme.titleSmall?.copyWith(fontSize: 13),
                ),
                Text(
                  '$locked locked · Avg battery $avgBattery%',
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (!allSecured)
            SizedBox(
              height: 34,
              child: FilledButton(
                onPressed: lockingAll ? null : onLockAll,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: textTheme.labelSmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: lockingAll
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Lock all'),
              ),
            ),
        ],
      ),
    );
  }
}

class _LowBatteryAlertStrip extends StatelessWidget {
  const _LowBatteryAlertStrip({required this.lowBatteryLocks});

  final List<SmartLock> lowBatteryLocks;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? SmartHomeColors.dangerDarkBg : SmartHomeColors.dangerLightBg;
    final fgColor =
        isDark ? SmartHomeColors.dangerDarkFg : SmartHomeColors.dangerLightFg;

    final names =
        lowBatteryLocks.map((l) => '${l.name} (${l.battery}%)').join(', ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fgColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Symbols.battery_alert_rounded,
            color: fgColor,
            fill: 1,
            size: 18,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Low battery (<20%) · ${lowBatteryLocks.length} ${lowBatteryLocks.length == 1 ? 'device' : 'devices'}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: fgColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 1),
                Text(
                  names,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: fgColor.withValues(alpha: 0.88),
                        fontSize: 11,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FirmwareUpdateNoticeStrip extends StatelessWidget {
  const _FirmwareUpdateNoticeStrip({
    required this.count,
    required this.active,
    required this.onTap,
  });

  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;
    final bgColor = isDark
        ? SmartHomeColors.lockedTileDarkBg
        : SmartHomeColors.lockedTileLightBg;
    final borderColor = isDark
        ? SmartHomeColors.lockedTileDarkBorder
        : SmartHomeColors.lockedTileLightBorder;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(
              Symbols.system_update_alt_rounded,
              size: 17,
              color: accent,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                '$count ${count == 1 ? 'padlock needs a' : 'padlocks have'} firmware update',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            Text(
              active ? 'Show all' : 'Filter',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactPadlockTile extends StatelessWidget {
  const _CompactPadlockTile({
    required this.lock,
    required this.isToggling,
    required this.cooldownSeconds,
    required this.onToggle,
    required this.onTap,
  });

  final SmartLock lock;
  final bool isToggling;
  final int cooldownSeconds;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  IconData _modelIcon(LockModelType model) {
    return switch (model) {
      LockModelType.uwbShackle => Symbols.radar_rounded,
      LockModelType.bioPadlock => Symbols.fingerprint_rounded,
      LockModelType.cargoScan => Symbols.local_shipping_rounded,
      LockModelType.solarPadlock => Symbols.solar_power_rounded,
      LockModelType.titanVault => Symbols.shield_lock_rounded,
      LockModelType.coreMini => Symbols.lock_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isLocked = lock.isLocked;

    final Color tileBg = lock.isOffline
        ? (isDark ? SmartHomeColors.darkCard : SmartHomeColors.lightSurface)
        : isLocked
            ? (isDark
                ? SmartHomeColors.lockedTileDarkBg
                : SmartHomeColors.lockedTileLightBg)
            : (isDark ? SmartHomeColors.darkCard : SmartHomeColors.lightSurface);

    final Color tileBorder = (lock.isLowBattery || lock.isOffline || lock.hasSecurityAlert)
        ? (isDark
            ? SmartHomeColors.dangerDarkFg.withValues(alpha: 0.65)
            : SmartHomeColors.dangerLightFg.withValues(alpha: 0.5))
        : isLocked
            ? (isDark
                ? SmartHomeColors.lockedTileDarkBorder
                : SmartHomeColors.lockedTileLightBorder)
            : (isDark
                ? SmartHomeColors.darkBorder
                : SmartHomeColors.lightBorder);

    final Color accentColor = lock.isOffline
        ? (isDark
            ? SmartHomeColors.dangerDarkFg
            : SmartHomeColors.dangerLightFg)
        : isLocked
            ? (isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight)
            : (isDark
                ? SmartHomeColors.unlockedDarkFg
                : SmartHomeColors.unlockedLightFg);

    final Color iconBg = lock.isOffline
        ? (isDark
            ? SmartHomeColors.dangerDarkBg
            : SmartHomeColors.dangerLightBg)
        : isLocked
            ? accentColor.withValues(alpha: isDark ? 0.2 : 0.12)
            : (isDark
                ? SmartHomeColors.unlockedDarkBg
                : SmartHomeColors.unlockedLightBg);

    final Color toggleBg = isLocked
        ? accentColor
        : (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : SmartHomeColors.lightSubtleSurface);
    final Color toggleFg = isLocked
        ? (isDark ? const Color(0xFF0F1117) : Colors.white)
        : colorScheme.onSurfaceVariant;

    final Color signalColor = lock.signalStrength >= -50
        ? (isDark
            ? SmartHomeColors.lockedDarkFg
            : SmartHomeColors.lockedLightFg)
        : lock.signalStrength >= -65
            ? (isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight)
            : lock.signalStrength >= -75
                ? (isDark
                    ? SmartHomeColors.unlockedDarkFg
                    : SmartHomeColors.unlockedLightFg)
                : (isDark
                    ? SmartHomeColors.dangerDarkFg
                    : SmartHomeColors.dangerLightFg);

    final Color fwAccent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: tileBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tileBorder,
          width: lock.isLowBattery ? 1.2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top row: icon + status label on left, compact toggle on right
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        _modelIcon(lock.model),
                        color: accentColor,
                        fill: isLocked ? 1 : 0,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        lock.isOffline
                            ? 'Offline'
                            : (isLocked ? 'Locked' : 'Open'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: accentColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Material(
                      color: (cooldownSeconds > 0 || lock.isOffline)
                          ? (isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : SmartHomeColors.lightSubtleSurface)
                          : toggleBg,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: (isToggling || cooldownSeconds > 0)
                            ? null
                            : onToggle,
                        customBorder: const CircleBorder(),
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: Center(
                            child: isToggling
                                ? SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: toggleFg,
                                    ),
                                  )
                                : lock.isOffline
                                    ? Icon(
                                        Symbols.wifi_off_rounded,
                                        size: 15,
                                        color: colorScheme.onSurfaceVariant,
                                      )
                                    : cooldownSeconds > 0
                                        ? Text(
                                            '${cooldownSeconds}s',
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                          )
                                        : Icon(
                                            isLocked
                                                ? Symbols.lock_rounded
                                                : Symbols
                                                    .lock_open_right_rounded,
                                            size: 16,
                                            fill: isLocked ? 1 : 0,
                                            color: toggleFg,
                                          ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Middle: name + model/zone + optional firmware note
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      lock.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontSize: 13.5,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${lock.model.shortName} · ${lock.zone}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    if (lock.hasSecurityAlert) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Symbols.crisis_alert_rounded,
                            size: 11.5,
                            color: isDark
                                ? SmartHomeColors.dangerDarkFg
                                : SmartHomeColors.dangerLightFg,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              lock.tamperAlert
                                  ? 'Tamper alert'
                                  : '${lock.failedAttempts} wrong PIN',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? SmartHomeColors.dangerDarkFg
                                    : SmartHomeColors.dangerLightFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else if (lock.hasFirmwareUpdate) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Symbols.system_update_alt_rounded,
                            size: 11.5,
                            color: fwAccent,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              'Update ${lock.model.latestFirmware} available',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: fwAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),

                // Footer: serial + varied signal + battery pill (red < 20%)
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              lock.serial,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                                color: colorScheme.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Icon(
                            Symbols.signal_cellular_alt_rounded,
                            size: 11.5,
                            color: signalColor,
                          ),
                          const SizedBox(width: 1),
                          Text(
                            '${lock.signalStrength}',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: signalColor,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: lock.isLowBattery
                            ? (isDark
                                ? SmartHomeColors.dangerDarkBg
                                : SmartHomeColors.dangerLightBg)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            lock.isLowBattery
                                ? Symbols.battery_alert_rounded
                                : Symbols.battery_5_bar_rounded,
                            size: 13,
                            fill: lock.isLowBattery ? 1 : 0,
                            color: lock.isLowBattery
                                ? (isDark
                                    ? SmartHomeColors.dangerDarkFg
                                    : SmartHomeColors.dangerLightFg)
                                : colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${lock.battery}%',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 11,
                              fontWeight: lock.isLowBattery
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: lock.isLowBattery
                                  ? (isDark
                                      ? SmartHomeColors.dangerDarkFg
                                      : SmartHomeColors.dangerLightFg)
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
