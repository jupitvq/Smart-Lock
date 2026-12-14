import 'dart:async';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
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
  Timer? _initialOfflineTimer;
  bool _initialTimedOut = false;

  @override
  void initState() {
    super.initState();
    _initLocksStream();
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final userEmail = widget.authService.currentUser?.email ?? 'Operator';
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;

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
                    _selectedIndex == 0
                        ? 'Padlocks'
                        : _selectedIndex == 1
                            ? 'Pair Device'
                            : 'Scenes',
                    style: textTheme.titleMedium?.copyWith(fontSize: 15.5),
                  ),
                  Text(
                    widget.useEmulator
                        ? '$userEmail · Emulator'
                        : userEmail,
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
            onPressed: () => widget.themeController.toggle(brightness),
            icon: Icon(
              isDark ? Symbols.light_mode_rounded : Symbols.dark_mode_rounded,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => widget.authService.signOut(),
            icon: const Icon(Symbols.logout_rounded, size: 20),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: StreamBuilder<LockSnapshotData>(
        stream: _sharedLocksStream,
        builder: (context, snapshot) {
          return IndexedStack(
            index: _selectedIndex,
            children: [
              LockListScreen(
                authService: widget.authService,
                lockService: widget.lockService,
                snapshot: snapshot,
                initialTimedOut: _initialTimedOut,
                onRetry: _retryStream,
                onOpenAutoPair: () => _goToTab(1),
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
          );
        },
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: borderColor)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _goToTab,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: Icon(Symbols.lock_rounded),
              selectedIcon: Icon(Symbols.lock_rounded, fill: 1),
              label: 'Padlocks',
            ),
            NavigationDestination(
              icon: Icon(Symbols.bluetooth_searching_rounded),
              selectedIcon: Icon(Symbols.bluetooth_searching_rounded, fill: 1),
              label: 'Pair',
            ),
            NavigationDestination(
              icon: Icon(Symbols.tune_rounded),
              selectedIcon: Icon(Symbols.tune_rounded, fill: 1),
              label: 'Scenes',
            ),
          ],
        ),
      ),
    );
  }
}
