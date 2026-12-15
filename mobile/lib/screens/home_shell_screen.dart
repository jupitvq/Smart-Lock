import 'dart:async';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/alert_model.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_update_dialog.dart';
import 'account_settings_screen.dart';
import 'alerts_screen.dart';
import 'auto_pair_screen.dart';
import 'lock_list_screen.dart';
import 'smart_scenes_screen.dart';

class HomeShellScreen extends StatefulWidget {
  const HomeShellScreen({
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
  State<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends State<HomeShellScreen> {
  int _selectedIndex = 0;

  // Single shared Firestore subscription for the entire shell so we never
  // open duplicate HTTP/1.1 streams against the local Firestore Emulator.
  late Stream<LockSnapshotData> _sharedLocksStream;
  final AlertPreferencesController _alertPrefs = AlertPreferencesController();
  final ReadNotificationsController _readNotifications =
      ReadNotificationsController();
  final AppUpdateService _appUpdateService = AppUpdateService();
  final ValueNotifier<AppUpdateCheckResult> _updateStatus =
      ValueNotifier<AppUpdateCheckResult>(
    const AppUpdateCheckResult(status: AppUpdateStatus.idle),
  );
  Timer? _initialOfflineTimer;
  bool _initialTimedOut = false;
  bool _promptedUpdate = false;

  @override
  void initState() {
    super.initState();
    _initLocksStream();
    _checkAppUpdateSilently();
  }

  Future<void> _checkAppUpdateSilently() async {
    _updateStatus.value = const AppUpdateCheckResult(
      status: AppUpdateStatus.checking,
    );
    final result = await _appUpdateService.checkForUpdate();
    if (!mounted) return;
    _updateStatus.value = result;

    if (result.hasUpdate && !_promptedUpdate && result.manifest != null) {
      _promptedUpdate = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showAppUpdateDialog(
          context: context,
          manifest: result.manifest!,
          updateService: _appUpdateService,
        );
      });
    }
  }

  void _initLocksStream() {
    _initialOfflineTimer?.cancel();
    _initialTimedOut = false;
    _sharedLocksStream = widget.lockService.watchLocks();
    _initialOfflineTimer = Timer(const Duration(seconds: 12), () {
      if (mounted) {
        setState(() => _initialTimedOut = true);
      }
    });
  }

  void _retryStream() {
    setState(_initLocksStream);
  }

  void _goToTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  void dispose() {
    _initialOfflineTimer?.cancel();
    _alertPrefs.dispose();
    _readNotifications.dispose();
    _updateStatus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final user = widget.authService.currentUser;
    final userLabel = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : (user?.email ?? 'Operator');
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;

    return StreamBuilder<LockSnapshotData>(
      stream: _sharedLocksStream,
      builder: (context, snapshot) {
        return ValueListenableBuilder<AlertPreferences>(
          valueListenable: _alertPrefs,
          builder: (context, prefs, _) {
            return ValueListenableBuilder<Set<String>>(
              valueListenable: _readNotifications,
              builder: (context, readIds, _) {
                final locks = snapshot.data?.locks ?? const [];
                final activeAlerts = buildPadlockAlerts(locks, prefs: prefs);
                final unreadAlerts =
                    activeAlerts.where((a) => !readIds.contains(a.id)).toList();
                final unreadCount = unreadAlerts.length;
                final hasCriticalUnread = unreadAlerts
                    .any((a) => a.severity == AlertSeverity.critical);

                return Scaffold(
                  appBar: AppBar(
                    toolbarHeight: 60,
                    titleSpacing: 16,
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: Container(height: 1, color: borderColor),
                    ),
                    title: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: isDark
                                ? SmartHomeColors.lockedTileDarkBg
                                : SmartHomeColors.lockedTileLightBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? SmartHomeColors.lockedTileDarkBorder
                                  : SmartHomeColors.lockedTileLightBorder,
                            ),
                          ),
                          child: Icon(
                            Symbols.lock_rounded,
                            size: 18,
                            fill: 1,
                            color: isDark
                                ? SmartHomeColors.seedDark
                                : SmartHomeColors.seedLight,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                switch (_selectedIndex) {
                                  0 => 'Padlocks',
                                  1 => 'Notifications',
                                  2 => 'Pair Device',
                                  _ => 'Automations',
                                },
                                style: textTheme.titleMedium?.copyWith(
                                  fontSize: 15.5,
                                ),
                              ),
                              Text(
                                widget.useEmulator
                                    ? '$userLabel · Emulator'
                                    : userLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      IconButton(
                        tooltip: isDark ? 'Light mode' : 'Dark mode',
                        onPressed: () =>
                            widget.themeController.toggle(brightness),
                        icon: Icon(
                          isDark
                              ? Symbols.light_mode_rounded
                              : Symbols.dark_mode_rounded,
                          size: 20,
                        ),
                      ),
                      ValueListenableBuilder<AppUpdateCheckResult>(
                        valueListenable: _updateStatus,
                        builder: (context, updateResult, _) {
                          return IconButton(
                            tooltip: updateResult.hasUpdate
                                ? 'Account & App Update available'
                                : 'Account settings',
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AccountSettingsScreen(
                                    authService: widget.authService,
                                    themeController: widget.themeController,
                                    alertPrefs: _alertPrefs,
                                    useEmulator: widget.useEmulator,
                                    appUpdateService: _appUpdateService,
                                    updateStatus: _updateStatus,
                                  ),
                                ),
                              );
                            },
                            icon: Badge(
                              isLabelVisible: updateResult.hasUpdate,
                              smallSize: 8,
                              child: const Icon(
                                Symbols.account_circle_rounded,
                                size: 22,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                  ),
                  body: IndexedStack(
                    index: _selectedIndex,
                    children: [
                      LockListScreen(
                        authService: widget.authService,
                        lockService: widget.lockService,
                        snapshot: snapshot,
                        initialTimedOut: _initialTimedOut,
                        onRetry: _retryStream,
                        onOpenAutoPair: () => _goToTab(2),
                      ),
                      AlertsScreen(
                        authService: widget.authService,
                        lockService: widget.lockService,
                        snapshot: snapshot,
                        alertPrefs: _alertPrefs,
                        readNotifications: _readNotifications,
                        onRetry: _retryStream,
                      ),
                      AutoPairScreen(
                        lockService: widget.lockService,
                        onPairedSuccess: () => _goToTab(0),
                      ),
                      SmartScenesScreen(
                        authService: widget.authService,
                        lockService: widget.lockService,
                        snapshot: snapshot,
                        onRetry: _retryStream,
                      ),
                    ],
                  ),
                  bottomNavigationBar: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: borderColor)),
                    ),
                    child: NavigationBar(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _goToTab,
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysShow,
                      destinations: [
                        const NavigationDestination(
                          icon: Icon(Symbols.lock_rounded),
                          selectedIcon: Icon(Symbols.lock_rounded, fill: 1),
                          label: 'Padlocks',
                        ),
                        NavigationDestination(
                          icon: Badge.count(
                            count: unreadCount,
                            isLabelVisible: unreadCount > 0,
                            backgroundColor: hasCriticalUnread
                                ? (isDark
                                    ? SmartHomeColors.dangerDarkFg
                                    : SmartHomeColors.dangerLightFg)
                                : (isDark
                                    ? SmartHomeColors.seedDark
                                    : SmartHomeColors.seedLight),
                            child: const Icon(Symbols.notifications_rounded),
                          ),
                          selectedIcon: Badge.count(
                            count: unreadCount,
                            isLabelVisible: unreadCount > 0,
                            backgroundColor: hasCriticalUnread
                                ? (isDark
                                    ? SmartHomeColors.dangerDarkFg
                                    : SmartHomeColors.dangerLightFg)
                                : (isDark
                                    ? SmartHomeColors.seedDark
                                    : SmartHomeColors.seedLight),
                            child: const Icon(
                              Symbols.notifications_rounded,
                              fill: 1,
                            ),
                          ),
                          label: 'Notifications',
                        ),
                        const NavigationDestination(
                          icon: Icon(Symbols.bluetooth_searching_rounded),
                          selectedIcon: Icon(
                            Symbols.bluetooth_searching_rounded,
                            fill: 1,
                          ),
                          label: 'Pair',
                        ),
                        const NavigationDestination(
                          icon: Icon(Symbols.auto_mode_rounded),
                          selectedIcon: Icon(
                            Symbols.auto_mode_rounded,
                            fill: 1,
                          ),
                          label: 'Automations',
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
