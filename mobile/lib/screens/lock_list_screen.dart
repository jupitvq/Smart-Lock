import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/battery_indicator.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import 'lock_detail_screen.dart';

enum _LockFilter { all, locked, unlocked, lowBattery }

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

  late Stream<LockSnapshotData> _locksStream;
  Timer? _offlineCheckTimer;
  bool _initialOfflineTimedOut = false;
  bool _lockingAll = false;
  String _searchQuery = '';
  _LockFilter _activeFilter = _LockFilter.all;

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

  @override
  void dispose() {
    _offlineCheckTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleToggleLock(SmartLock lock) async {
    final user = widget.authService.currentUser;
    if (user == null || _togglingIds.contains(lock.id)) return;

    setState(() => _togglingIds.add(lock.id));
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

  List<SmartLock> _applyFilters(List<SmartLock> locks) {
    final q = _searchQuery.trim().toLowerCase();
    return locks.where((lock) {
      final matchesFilter = switch (_activeFilter) {
        _LockFilter.all => true,
        _LockFilter.locked => lock.isLocked,
        _LockFilter.unlocked => !lock.isLocked,
        _LockFilter.lowBattery => lock.isLowBattery,
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return lock.name.toLowerCase().contains(q) ||
          lock.serial.toLowerCase().contains(q) ||
          lock.model.displayName.toLowerCase().contains(q) ||
          lock.room.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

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
          return const LoadingStateView(message: 'Syncing smart home mesh...');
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
                'Use the Auto-Pair Radar to discover nearby BLE / Matter padlocks.',
            actionLabel: 'Auto-Pair Device',
            onAction: widget.onOpenAutoPair ?? _retry,
          );
        }

        final lockedCount = allLocks.where((l) => l.isLocked).length;
        final unlockedCount = allLocks.length - lockedCount;
        final lowBatteryLocks =
            allLocks.where((lock) => lock.isLowBattery).toList();
        final filteredLocks = _applyFilters(allLocks);

        return RefreshIndicator(
          onRefresh: () async => _retry(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
            children: [
              // Flagship IoT Home Security Pulse Banner
              _HomeSecurityPulseHero(
                total: allLocks.length,
                locked: lockedCount,
                unlocked: unlockedCount,
                lowBatteryCount: lowBatteryLocks.length,
                lockingAll: _lockingAll,
                onLockAll: () => _handleLockAll(allLocks),
              ),
              const SizedBox(height: 14),

              // Offline cache indicator
              if (data.isFromCache) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.tertiaryContainer.withValues(alpha: 0.7),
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
                          'Offline mode — showing cached lock states.',
                          style: textTheme.labelMedium?.copyWith(
                            color: colorScheme.onTertiaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Low-battery warning card
              if (lowBatteryLocks.isNotEmpty) ...[
                _LowBatteryWarningCard(lowBatteryLocks: lowBatteryLocks),
                const SizedBox(height: 14),
              ],

              // Pill Search Bar
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search lock, serial, room, or model...',
                  prefixIcon: const Icon(Symbols.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Symbols.close_rounded),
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
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide(
                      color: colorScheme.primary,
                      width: 1.5,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterPill(
                      label: 'All (${allLocks.length})',
                      icon: Symbols.grid_view_rounded,
                      selected: _activeFilter == _LockFilter.all,
                      onSelected: () =>
                          setState(() => _activeFilter = _LockFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _FilterPill(
                      label: 'Locked ($lockedCount)',
                      icon: Symbols.lock_rounded,
                      selected: _activeFilter == _LockFilter.locked,
                      onSelected: () =>
                          setState(() => _activeFilter = _LockFilter.locked),
                    ),
                    const SizedBox(width: 8),
                    _FilterPill(
                      label: 'Unlocked ($unlockedCount)',
                      icon: Symbols.lock_open_right_rounded,
                      selected: _activeFilter == _LockFilter.unlocked,
                      onSelected: () =>
                          setState(() => _activeFilter = _LockFilter.unlocked),
                    ),
                    const SizedBox(width: 8),
                    _FilterPill(
                      label: 'Low Battery (${lowBatteryLocks.length})',
                      icon: Symbols.battery_alert_rounded,
                      selected: _activeFilter == _LockFilter.lowBattery,
                      onSelected: () => setState(
                        () => _activeFilter = _LockFilter.lowBattery,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text(
                  'Smart Padlocks',
                  style: textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),

              if (filteredLocks.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: EmptyStateView(
                    icon: Symbols.search_off_rounded,
                    title: 'No matching padlocks',
                    subtitle: _searchQuery.isNotEmpty
                        ? 'No locks matched "$_searchQuery".'
                        : 'No locks match the selected filter.',
                    actionLabel: 'Reset Filters',
                    onAction: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                        _activeFilter = _LockFilter.all;
                      });
                    },
                  ),
                )
              else
                ...filteredLocks.map(
                  (lock) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _SmartLockTile(
                      lock: lock,
                      isToggling: _togglingIds.contains(lock.id),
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

class _HomeSecurityPulseHero extends StatelessWidget {
  const _HomeSecurityPulseHero({
    required this.total,
    required this.locked,
    required this.unlocked,
    required this.lowBatteryCount,
    required this.lockingAll,
    required this.onLockAll,
  });

  final int total;
  final int locked;
  final int unlocked;
  final int lowBatteryCount;
  final bool lockingAll;
  final VoidCallback onLockAll;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final allSecured = unlocked == 0;

    final startColor = allSecured
        ? (isDark ? const Color(0xFF103121) : const Color(0xFF0F6D3E))
        : (isDark ? const Color(0xFF3A270B) : const Color(0xFFC26401));
    final endColor = allSecured
        ? (isDark ? const Color(0xFF0C2234) : const Color(0xFF0B57D0))
        : (isDark ? const Color(0xFF2B1B12) : const Color(0xFF9A3412));

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [startColor, endColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  allSecured
                      ? Symbols.verified_user_rounded
                      : Symbols.lock_open_right_rounded,
                  color: Colors.white,
                  fill: 1,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      allSecured
                          ? 'Home Fully Secured'
                          : '$unlocked ${unlocked == 1 ? 'Padlock' : 'Padlocks'} Open',
                      style: textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      '$locked of $total locked · Matter & BLE Mesh Active',
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _HeroChip(
                icon: Symbols.sensors_rounded,
                label: '$total Online',
              ),
              const SizedBox(width: 8),
              _HeroChip(
                icon: lowBatteryCount > 0
                    ? Symbols.battery_alert_rounded
                    : Symbols.battery_charging_full_rounded,
                label: lowBatteryCount > 0
                    ? '$lowBatteryCount Low Batt'
                    : 'Batteries OK',
              ),
              const Spacer(),
              if (!allSecured)
                FilledButton.tonalIcon(
                  onPressed: lockingAll ? null : onLockAll,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF111827),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  icon: lockingAll
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Symbols.lock_rounded, size: 16, fill: 1),
                  label: Text(lockingAll ? 'Locking' : 'Lock All'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.white,
                  fontSize: 11,
                ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      showCheckmark: false,
      selected: selected,
      onSelected: (_) => onSelected(),
      avatar: Icon(
        icon,
        size: 16,
        fill: selected ? 1 : 0,
        color: selected
            ? colorScheme.onSecondaryContainer
            : colorScheme.onSurfaceVariant,
      ),
      label: Text(label),
      selectedColor: colorScheme.secondaryContainer,
      backgroundColor: Theme.of(context).cardTheme.color,
      labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurfaceVariant,
          ),
    );
  }
}

class _LowBatteryWarningCard extends StatelessWidget {
  const _LowBatteryWarningCard({required this.lowBatteryLocks});

  final List<SmartLock> lowBatteryLocks;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? SmartHomeColors.dangerDarkBg : SmartHomeColors.dangerLightBg;
    final fgColor =
        isDark ? SmartHomeColors.dangerDarkFg : SmartHomeColors.dangerLightFg;

    final count = lowBatteryLocks.length;
    final names =
        lowBatteryLocks.map((l) => '${l.name} (${l.battery}%)').join(' · ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: fgColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Symbols.battery_alert_rounded,
              color: fgColor,
              fill: 1,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Low battery warning · $count ${count == 1 ? 'lock' : 'locks'}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: fgColor,
                        fontSize: 13.5,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  names,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: fgColor.withValues(alpha: 0.9),
                        fontSize: 12,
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

class _SmartLockTile extends StatelessWidget {
  const _SmartLockTile({
    required this.lock,
    required this.isToggling,
    required this.onToggle,
    required this.onTap,
  });

  final SmartLock lock;
  final bool isToggling;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final iconBg = lock.isLocked
        ? (isDark
            ? SmartHomeColors.lockedDarkBg
            : SmartHomeColors.lockedLightBg)
        : (isDark
            ? SmartHomeColors.unlockedDarkBg
            : SmartHomeColors.unlockedLightBg);
    final iconFg = lock.isLocked
        ? (isDark
            ? SmartHomeColors.lockedDarkFg
            : SmartHomeColors.lockedLightFg)
        : (isDark
            ? SmartHomeColors.unlockedDarkFg
            : SmartHomeColors.unlockedLightFg);

    final updatedLabel = lock.updatedAt != null
        ? DateFormat.MMMd().add_jm().format(lock.updatedAt!)
        : 'Just now';

    final capabilityTags = <String>[
      if (lock.features.autoLockEnabled)
        'Auto-Lock ${lock.features.autoLockSeconds}s',
      if (lock.supports(LockCapability.uwbProximity) &&
          lock.features.proximityUnlockEnabled)
        'UWB',
      if (lock.supports(LockCapability.biometric) &&
          lock.features.biometricEnabled)
        'Biometric',
      if (lock.supports(LockCapability.nfcTap) && lock.features.nfcEnabled)
        'NFC',
      if (lock.supports(LockCapability.dualAuth) &&
          lock.features.dualAuthEnabled)
        'Dual-Auth',
    ];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(24),
        border: lock.isLowBattery
            ? Border.all(
                color: (isDark
                        ? SmartHomeColors.dangerDarkFg
                        : SmartHomeColors.dangerLightFg)
                    .withValues(alpha: 0.45),
                width: 1.2,
              )
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        lock.isLocked
                            ? Symbols.lock_rounded
                            : Symbols.lock_open_right_rounded,
                        color: iconFg,
                        fill: lock.isLocked ? 1 : 0,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lock.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontSize: 15.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${lock.model.displayName} · ${lock.room}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${lock.serial} · ${lock.signalStrength} dBm · $updatedLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(status: lock.status),
                  ],
                ),
                if (capabilityTags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: capabilityTags
                        .map(
                          (tag) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              tag,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: BatteryIndicator(
                        battery: lock.battery,
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 14),
                    FilledButton.tonalIcon(
                      onPressed: isToggling ? null : onToggle,
                      style: FilledButton.styleFrom(
                        backgroundColor: lock.isLocked
                            ? (isDark
                                ? SmartHomeColors.unlockedDarkBg
                                : SmartHomeColors.unlockedLightBg)
                            : (isDark
                                ? SmartHomeColors.lockedDarkBg
                                : SmartHomeColors.lockedLightBg),
                        foregroundColor: lock.isLocked
                            ? (isDark
                                ? SmartHomeColors.unlockedDarkFg
                                : SmartHomeColors.unlockedLightFg)
                            : (isDark
                                ? SmartHomeColors.lockedDarkFg
                                : SmartHomeColors.lockedLightFg),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      icon: isToggling
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                strokeCap: StrokeCap.round,
                                color: lock.isLocked
                                    ? (isDark
                                        ? SmartHomeColors.unlockedDarkFg
                                        : SmartHomeColors.unlockedLightFg)
                                    : (isDark
                                        ? SmartHomeColors.lockedDarkFg
                                        : SmartHomeColors.lockedLightFg),
                              ),
                            )
                          : Icon(
                              lock.isLocked
                                  ? Symbols.lock_open_right_rounded
                                  : Symbols.lock_rounded,
                              size: 17,
                              fill: lock.isLocked ? 0 : 1,
                            ),
                      label: Text(
                        isToggling
                            ? (lock.isLocked ? 'Unlocking' : 'Locking')
                            : (lock.isLocked ? 'Unlock' : 'Lock'),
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
