import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/battery_indicator.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import 'lock_detail_screen.dart';

class LockListScreen extends StatefulWidget {
  const LockListScreen({
    super.key,
    required this.authService,
    required this.lockService,
    required this.themeController,
    required this.useEmulator,
  });

  final AuthService authService;
  final LockService lockService;
  final ThemeController themeController;
  final bool useEmulator;

  @override
  State<LockListScreen> createState() => _LockListScreenState();
}

class _LockListScreenState extends State<LockListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _togglingIds = <String>{};

  late Stream<LockSnapshotData> _locksStream;
  Timer? _offlineCheckTimer;
  bool _initialOfflineTimedOut = false;
  String _searchQuery = '';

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
          SnackBar(
            content: Text(describeFirestoreError(e)),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _togglingIds.remove(lock.id));
      }
    }
  }

  List<SmartLock> _filterLocks(List<SmartLock> locks) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return locks;
    return locks
        .where(
          (l) =>
              l.name.toLowerCase().contains(q) ||
              l.serial.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text(
              'Lock Manager',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            if (widget.useEmulator) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'EMULATOR',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle theme',
            onPressed: () => widget.themeController.toggle(brightness),
            icon: Icon(
              brightness == Brightness.dark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => widget.authService.signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: StreamBuilder<LockSnapshotData>(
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
            return const LoadingStateView(message: 'Loading smart locks...');
          }

          final data = snapshot.data!;
          final allLocks = data.locks;

          // If Firestore only has an empty local cache and still hasn't reached
          // the server after our timeout, surface an explicit offline error state.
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
              icon: Icons.lock_outline_rounded,
              title: 'No smart locks found',
              subtitle:
                  'Add a lock on the web console or run the seed script to populate sample locks.',
              actionLabel: 'Refresh',
              onAction: _retry,
            );
          }

          final lowBatteryLocks =
              allLocks.where((lock) => lock.isLowBattery).toList();
          final filteredLocks = _filterLocks(allLocks);

          return RefreshIndicator(
            onRefresh: () async => _retry(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                if (data.isFromCache) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.tertiaryContainer
                          .withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 18,
                          color: colorScheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Offline mode — displaying cached lock data.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onTertiaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (lowBatteryLocks.isNotEmpty) ...[
                  _LowBatteryWarningBanner(lowBatteryLocks: lowBatteryLocks),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Search by name or serial...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (filteredLocks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: EmptyStateView(
                      icon: Icons.search_off_rounded,
                      title: 'No matching locks',
                      subtitle:
                          'No locks matched "$_searchQuery". Try another name or serial.',
                      actionLabel: 'Clear Search',
                      onAction: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
                  )
                else
                  ...filteredLocks.map(
                    (lock) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _LockCard(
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
      ),
    );
  }
}

class _LowBatteryWarningBanner extends StatelessWidget {
  const _LowBatteryWarningBanner({required this.lowBatteryLocks});

  final List<SmartLock> lowBatteryLocks;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? const Color(0xFF7F1D1D).withValues(alpha: 0.4)
        : const Color(0xFFFEF2F2);
    final borderColor =
        isDark ? const Color(0xFFDC2626).withValues(alpha: 0.5) : const Color(0xFFFECACA);
    final fgColor = isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);

    final count = lowBatteryLocks.length;
    final names = lowBatteryLocks.map((l) => '${l.name} (${l.battery}%)').join(', ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.battery_alert_rounded, color: fgColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Low battery warning ($count ${count == 1 ? 'lock' : 'locks'} under 20%)',
                  style: TextStyle(
                    color: fgColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  names,
                  style: TextStyle(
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

class _LockCard extends StatelessWidget {
  const _LockCard({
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
    final updatedLabel = lock.updatedAt != null
        ? DateFormat.MMMd().add_jm().format(lock.updatedAt!)
        : 'Just now';

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: lock.isLowBattery
              ? (isDark
                  ? const Color(0xFFDC2626).withValues(alpha: 0.6)
                  : const Color(0xFFFCA5A5))
              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          lock.serial,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                fontFamily: 'monospace',
                                color: colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(status: lock.status),
                ],
              ),
              const SizedBox(height: 14),
              BatteryIndicator(battery: lock.battery),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Updated $updatedLabel',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: isToggling ? null : onToggle,
                    icon: isToggling
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            lock.isLocked
                                ? Icons.lock_open_rounded
                                : Icons.lock_rounded,
                            size: 16,
                          ),
                    label: Text(
                      isToggling
                          ? (lock.isLocked ? 'Unlocking...' : 'Locking...')
                          : (lock.isLocked ? 'Unlock' : 'Lock'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
