import 'dart:async';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_views.dart';
import 'lock_detail_screen.dart';

class LockListScreen extends StatefulWidget {
  const LockListScreen({
    super.key,
    required this.authService,
    required this.lockService,
    this.onOpenAutoPair,
  });

  final AuthService authService;
  final LockService lockService;
  final VoidCallback? onOpenAutoPair;

  @override
  State<LockListScreen> createState() => _LockListScreenState();
}

class _LockListScreenState extends State<LockListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _togglingIds = <String>{};
  final Map<String, DateTime> _cooldownUntil = <String, DateTime>{};

  late Stream<LockSnapshotData> _locksStream;
  Timer? _offlineCheckTimer;
  Timer? _cooldownTicker;
  bool _initialOfflineTimedOut = false;
  bool _lockingAll = false;
  String _searchQuery = '';
  String _selectedRoom = 'All rooms';

  @override
  void initState() {
    super.initState();
    _initStream();
  }

  void _initStream() {
    _offlineCheckTimer?.cancel();
    _initialOfflineTimedOut = false;
    _locksStream = widget.lockService.watchLocks();
    _offlineCheckTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() => _initialOfflineTimedOut = true);
      }
    });
  }

  void _retry() {
    setState(_initStream);
  }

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
    _cooldownTicker = Timer.periodic(const Duration(milliseconds: 300), (t) {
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
    _offlineCheckTimer?.cancel();
    _cooldownTicker?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleToggleLock(SmartLock lock) async {
    final user = widget.authService.currentUser;
    if (user == null || _togglingIds.contains(lock.id)) return;
    final cd = _cooldownSecondsFor(lock.id);
    if (cd > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${lock.name} cooling down (${cd}s)...'),
        ),
      );
      return;
    }

    setState(() => _togglingIds.add(lock.id));
    try {
      final next = await widget.lockService.toggleLockStatus(
        lockId: lock.id,
        currentStatus: lock.status,
        userId: user.uid,
      );
      _startCooldown(lock.id, seconds: 4);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${lock.name} ${next == LockStatus.locked ? 'locked' : 'unlocked'} · synced',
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
              'Secured $count ${count == 1 ? 'padlock' : 'padlocks'}!',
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

    return StreamBuilder<LockSnapshotData>(
      stream: _locksStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final err = snapshot.error!;
          return ErrorStateView(
            title: isLikelyNetworkError(err)
                ? 'No internet connection'
                : 'Failed to load locks',
            message: describeFirestoreError(err),
            isNetworkError: isLikelyNetworkError(err),
            onRetry: _retry,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          if (_initialOfflineTimedOut) {
            return ErrorStateView(
              title: 'Unable to reach Firebase',
              message:
                  'Check your internet connection or verify that the Firebase Emulator Suite is running.',
              isNetworkError: true,
              onRetry: _retry,
            );
          }
          return const LoadingStateView(message: 'Connecting smart home...');
        }

        final data = snapshot.data!;
        final allLocks = data.locks;

        if (data.isFromCache && allLocks.isEmpty && _initialOfflineTimedOut) {
          return ErrorStateView(
            title: 'No internet connection',
            message:
                'Cannot sync your locks while offline. Reconnect and tap Try Again.',
            isNetworkError: true,
            onRetry: _retry,
          );
        }

        if (allLocks.isEmpty) {
          return EmptyStateView(
            icon: Symbols.home_iot_device_rounded,
            title: 'No smart locks paired',
            subtitle:
                'Use Auto-Pair Radar to discover nearby BLE, UWB & Matter padlocks.',
            actionLabel: 'Auto-Pair Device',
            onAction: widget.onOpenAutoPair ?? _retry,
          );
        }

        final rooms = <String>[
          'All rooms',
          'Low battery',
          ...{for (final l in allLocks) l.room},
        ];
        final effectiveRoom =
            rooms.contains(_selectedRoom) ? _selectedRoom : 'All rooms';

        final lockedCount = allLocks.where((l) => l.isLocked).length;
        final unlockedCount = allLocks.length - lockedCount;
        final lowBatteryLocks =
            allLocks.where((lock) => lock.isLowBattery).toList();
        final avgBattery = (allLocks
                    .map((l) => l.battery)
                    .reduce((a, b) => a + b) /
                allLocks.length)
            .round();

        final q = _searchQuery.trim().toLowerCase();
        final filteredLocks = allLocks.where((lock) {
          if (effectiveRoom == 'Low battery' && !lock.isLowBattery) {
            return false;
          } else if (effectiveRoom != 'All rooms' &&
              effectiveRoom != 'Low battery' &&
              lock.room != effectiveRoom) {
            return false;
          }
          if (q.isEmpty) return true;
          return lock.name.toLowerCase().contains(q) ||
              lock.serial.toLowerCase().contains(q) ||
              lock.model.displayName.toLowerCase().contains(q) ||
              lock.room.toLowerCase().contains(q);
        }).toList();

        return RefreshIndicator(
          onRefresh: () async => _retry(),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Big clean Editorial Smart Home Headline (Ref #4)
                    Text(
                      'Your home,\nconnected',
                      style: textTheme.headlineMedium?.copyWith(fontSize: 28),
                    ),
                    const SizedBox(height: 16),

                    // Frosted Home Status Telemetry Card (Ref #4 + #1)
                    _HomeStatusFrostedCard(
                      total: allLocks.length,
                      locked: lockedCount,
                      unlocked: unlockedCount,
                      avgBattery: avgBattery,
                      lockingAll: _lockingAll,
                      onLockAll: () => _handleLockAll(allLocks),
                    ),
                    const SizedBox(height: 14),

                    // Weekly Security Activity Bar Chart (Ref #2 + #4)
                    _WeeklySecurityChartCard(
                      lockedCount: lockedCount,
                      totalCount: allLocks.length,
                    ),
                    const SizedBox(height: 14),

                    // Offline Banner
                    if (data.isFromCache) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.tertiaryContainer
                              .withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Symbols.cloud_off_rounded,
                              size: 18,
                              color: colorScheme.onTertiaryContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Offline mode — showing cached devices.',
                                style: textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onTertiaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Low Battery Alert Card (compact high-contrast coral)
                    if (lowBatteryLocks.isNotEmpty) ...[
                      _LowBatteryAlertStrip(lowBatteryLocks: lowBatteryLocks),
                      const SizedBox(height: 14),
                    ],

                    // Pill Room Tabs (Ref #4 + #1)
                    SizedBox(
                      height: 40,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: rooms.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final room = rooms[index];
                          final selected = room == effectiveRoom;
                          final activeBg = isDark
                              ? SmartHomeColors.darkLavender
                              : SmartHomeColors.lightMintFg;
                          final activeFg =
                              isDark ? const Color(0xFF140F24) : Colors.white;

                          return GestureDetector(
                            onTap: () => setState(() => _selectedRoom = room),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? activeBg
                                    : (isDark
                                        ? SmartHomeColors.darkCard
                                        : Colors.white),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Center(
                                child: Text(
                                  room,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: selected
                                        ? activeFg
                                        : colorScheme.onSurfaceVariant,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Sleek Pill Search
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'Search lock, serial, or model...',
                        prefixIcon: const Icon(Symbols.search_rounded, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                                icon: const Icon(Symbols.close_rounded, size: 18),
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Section Title Row (Ref #4 + #2)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Smart locks',
                          style: textTheme.titleLarge?.copyWith(fontSize: 18),
                        ),
                        Text(
                          '${filteredLocks.length} devices',
                          style: textTheme.labelMedium?.copyWith(
                            color: isDark
                                ? SmartHomeColors.darkLavender
                                : SmartHomeColors.lightMintFg,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ]),
                ),
              ),

              if (filteredLocks.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 96),
                    child: EmptyStateView(
                      icon: Symbols.search_off_rounded,
                      title: 'No matching locks',
                      subtitle: 'Try another room pill or search keyword.',
                      actionLabel: 'Show All Rooms',
                      onAction: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _selectedRoom = 'All rooms';
                        });
                      },
                    ),
                  ),
                )
              else
                // 2-COLUMN SMART HOME DEVICE GRID (Ref #1, #2, #3, #4!)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 108),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.84,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final lock = filteredLocks[index];
                        return _IoTDeviceGridTile(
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
          ),
        );
      },
    );
  }
}

class _HomeStatusFrostedCard extends StatelessWidget {
  const _HomeStatusFrostedCard({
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
    final allSecured = unlocked == 0;

    final cardBg = isDark
        ? SmartHomeColors.darkCard
        : SmartHomeColors.lightMintSurface;
    final iconCircleBg = isDark
        ? SmartHomeColors.darkLavender.withValues(alpha: 0.18)
        : Colors.white.withValues(alpha: 0.78);
    final accentFg =
        isDark ? SmartHomeColors.darkLavender : SmartHomeColors.lightMintFg;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: iconCircleBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  allSecured
                      ? Symbols.verified_user_rounded
                      : Symbols.home_iot_device_rounded,
                  color: accentFg,
                  fill: 1,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Home status',
                      style: textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: allSecured
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFF59E0B),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            allSecured
                                ? 'All locks secured'
                                : '$unlocked ${unlocked == 1 ? 'lock' : 'locks'} open',
                            style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Right mini telemetry columns (Ref #4!)
              Container(
                width: 1,
                height: 30,
                color: Theme.of(context)
                    .colorScheme
                    .outlineVariant
                    .withValues(alpha: 0.45),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  Text(
                    '$avgBattery%',
                    style: textTheme.titleSmall?.copyWith(fontSize: 14),
                  ),
                  Text(
                    'Avg Batt',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  Text(
                    '$locked/$total',
                    style: textTheme.titleSmall?.copyWith(fontSize: 14),
                  ),
                  Text(
                    'Locked',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (!allSecured) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: FilledButton.icon(
                onPressed: lockingAll ? null : onLockAll,
                style: FilledButton.styleFrom(
                  backgroundColor: isDark
                      ? SmartHomeColors.darkLime
                      : SmartHomeColors.lightMintFg,
                  foregroundColor:
                      isDark ? const Color(0xFF121212) : Colors.white,
                ),
                icon: lockingAll
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Symbols.lock_rounded, size: 17, fill: 1),
                label: Text(
                  lockingAll
                      ? 'Securing All Locks...'
                      : 'Secure All $unlocked Open Locks',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeeklySecurityChartCard extends StatelessWidget {
  const _WeeklySecurityChartCard({
    required this.lockedCount,
    required this.totalCount,
  });

  final int lockedCount;
  final int totalCount;

  static const List<({String day, double height, int events, bool highlight})>
      _bars = [
    (day: 'Mon', height: 0.56, events: 14, highlight: false),
    (day: 'Tue', height: 0.42, events: 10, highlight: false),
    (day: 'Wed', height: 0.92, events: 28, highlight: true),
    (day: 'Thu', height: 0.64, events: 17, highlight: false),
    (day: 'Fri', height: 0.50, events: 12, highlight: false),
    (day: 'Sat', height: 0.72, events: 21, highlight: false),
    (day: 'Sun', height: 0.60, events: 16, highlight: false),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: isDark ? SmartHomeColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x080F172A),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Symbols.bar_chart_rounded,
                    size: 18,
                    color: isDark
                        ? SmartHomeColors.darkLavender
                        : SmartHomeColors.seedLight,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Access Activity',
                    style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? SmartHomeColors.darkLime.withValues(alpha: 0.16)
                      : SmartHomeColors.lightMintSurface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '118 events · $lockedCount/$totalCount locked',
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    color: isDark
                        ? SmartHomeColors.darkLime
                        : SmartHomeColors.lightMintFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 76,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: _bars.map((bar) {
                final barColor = bar.highlight
                    ? (isDark
                        ? SmartHomeColors.darkLime
                        : SmartHomeColors.seedLight)
                    : (isDark
                        ? SmartHomeColors.darkLavender.withValues(alpha: 0.55)
                        : SmartHomeColors.seedLight.withValues(alpha: 0.18));

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 24,
                        height: 52 * bar.height,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: bar.highlight
                            ? Center(
                                child: Text(
                                  '${bar.events}',
                                  style: textTheme.labelSmall?.copyWith(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? const Color(0xFF121212)
                                        : Colors.white,
                                  ),
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        bar.day,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 10,
                          color: bar.highlight
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant,
                          fontWeight:
                              bar.highlight ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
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
        lowBatteryLocks.map((l) => '${l.name} (${l.battery}%)').join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(
            Symbols.battery_alert_rounded,
            color: fgColor,
            fill: 1,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Low battery (<20%) · ${lowBatteryLocks.length} ${lowBatteryLocks.length == 1 ? 'device' : 'devices'}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fgColor,
                        fontSize: 12,
                      ),
                ),
                Text(
                  names,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: fgColor.withValues(alpha: 0.9),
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

class _IoTDeviceGridTile extends StatelessWidget {
  const _IoTDeviceGridTile({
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
      LockModelType.aegisUwb => Symbols.radar_rounded,
      LockModelType.visionCam => Symbols.videocam_rounded,
      LockModelType.sentinelBio => Symbols.fingerprint_rounded,
      LockModelType.solarGate => Symbols.solar_power_rounded,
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

    // Ref #1 (Glowing Blue active tile in Light) + Ref #2 (Lavender active tile in Dark)
    final Color primaryText;
    final Color secondaryText;
    final Color iconBg;
    final Color iconColor;
    final Decoration decoration;

    if (isLocked) {
      if (isDark) {
        primaryText = const Color(0xFF140F24);
        secondaryText = const Color(0xFF2D234A);
        iconBg = const Color(0xFF140F24).withValues(alpha: 0.12);
        iconColor = const Color(0xFF140F24);
        decoration = BoxDecoration(
          color: SmartHomeColors.darkLavender,
          borderRadius: BorderRadius.circular(26),
        );
      } else {
        primaryText = Colors.white;
        secondaryText = Colors.white.withValues(alpha: 0.8);
        iconBg = Colors.white.withValues(alpha: 0.18);
        iconColor = Colors.white;
        decoration = BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              SmartHomeColors.lightActiveTileStart,
              SmartHomeColors.lightActiveTileEnd,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x303D5CFF),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        );
      }
    } else {
      primaryText = colorScheme.onSurface;
      secondaryText = colorScheme.onSurfaceVariant;
      iconBg = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : SmartHomeColors.lightCanvas;
      iconColor = isDark
          ? SmartHomeColors.unlockedDarkFg
          : SmartHomeColors.unlockedLightFg;
      decoration = BoxDecoration(
        color: isDark ? SmartHomeColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: lock.isLowBattery
              ? (isDark
                  ? SmartHomeColors.dangerDarkFg
                  : SmartHomeColors.dangerLightFg)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : const Color(0xFFE5EAF3)),
          width: lock.isLowBattery ? 1.4 : 1,
        ),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0A0F172A),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      decoration: decoration,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(26),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Model Icon + Vertical Pill Toggle (Ref #1!)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        _modelIcon(lock.model),
                        color: iconColor,
                        fill: isLocked ? 1 : 0,
                        size: 22,
                      ),
                    ),
                    // Interactive Pill Toggle Button
                    GestureDetector(
                      onTap: (isToggling || cooldownSeconds > 0)
                          ? null
                          : onToggle,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 34,
                        height: 50,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isLocked
                              ? (isDark
                                  ? const Color(0xFF140F24)
                                      .withValues(alpha: 0.22)
                                  : Colors.white.withValues(alpha: 0.28))
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.1)
                                  : const Color(0xFFE7ECF5)),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: isToggling
                            ? Center(
                                child: SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: primaryText,
                                  ),
                                ),
                              )
                            : cooldownSeconds > 0
                                ? Center(
                                    child: Text(
                                      '${cooldownSeconds}s',
                                      style: textTheme.labelSmall?.copyWith(
                                        fontSize: 9.5,
                                        color: primaryText,
                                      ),
                                    ),
                                  )
                                : Align(
                                    alignment: isLocked
                                        ? Alignment.topCenter
                                        : Alignment.bottomCenter,
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: isLocked
                                            ? (isDark
                                                ? SmartHomeColors.darkLime
                                                : Colors.white)
                                            : (isDark
                                                ? Colors.white70
                                                : Colors.white),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isLocked
                                            ? Symbols.lock_rounded
                                            : Symbols.lock_open_right_rounded,
                                        size: 13,
                                        fill: isLocked ? 1 : 0,
                                        color: isLocked
                                            ? (isDark
                                                ? const Color(0xFF140F24)
                                                : SmartHomeColors.seedLight)
                                            : SmartHomeColors.unlockedLightFg,
                                      ),
                                    ),
                                  ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),

                // Device Name & Model Subtitle
                Text(
                  lock.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: primaryText,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${lock.model.shortName} · ${lock.room}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: secondaryText,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 10),

                // Bottom Status & Battery Row (Red Warning < 20%)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isLocked ? 'LOCKED' : 'OPEN',
                      style: textTheme.labelSmall?.copyWith(
                        color: isLocked
                            ? primaryText
                            : (isDark
                                ? SmartHomeColors.unlockedDarkFg
                                : SmartHomeColors.unlockedLightFg),
                        fontSize: 10.5,
                        letterSpacing: 0.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: lock.isLowBattery
                            ? const Color(0xFFEF4444)
                            : (isLocked
                                ? (isDark
                                    ? const Color(0xFF140F24)
                                        .withValues(alpha: 0.16)
                                    : Colors.white.withValues(alpha: 0.22))
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : SmartHomeColors.lightCanvas)),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            lock.isLowBattery
                                ? Symbols.battery_alert_rounded
                                : Symbols.battery_5_bar_rounded,
                            size: 12,
                            fill: lock.isLowBattery ? 1 : 0,
                            color: lock.isLowBattery
                                ? Colors.white
                                : primaryText,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${lock.battery}%',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10.5,
                              color: lock.isLowBattery
                                  ? Colors.white
                                  : primaryText,
                              fontWeight: FontWeight.w700,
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
