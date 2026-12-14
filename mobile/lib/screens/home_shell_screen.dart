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

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 18,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDark
                    ? SmartHomeColors.darkLavender.withValues(alpha: 0.2)
                    : SmartHomeColors.lightMintSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Symbols.shield_lock_rounded,
                size: 20,
                fill: 1,
                color: isDark
                    ? SmartHomeColors.darkLavender
                    : SmartHomeColors.lightMintFg,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedIndex == 0
                        ? 'Padlock Fleet'
                        : _selectedIndex == 1
                            ? 'Auto-Pair Radar'
                            : 'Security Scenes',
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
          _CircleHeaderButton(
            tooltip: isDark ? 'Light mode' : 'Dark mode',
            icon: isDark
                ? Symbols.light_mode_rounded
                : Symbols.dark_mode_rounded,
            onTap: () => widget.themeController.toggle(brightness),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _CircleHeaderButton(
              tooltip: 'Sign out',
              icon: Symbols.logout_rounded,
              onTap: () => widget.authService.signOut(),
            ),
          ),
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
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Container(
            height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1D1830) : Colors.white,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.45)
                      : const Color(0x180F172A),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _FloatingNavItem(
                  icon: Symbols.lock_rounded,
                  label: 'Padlocks',
                  selected: _selectedIndex == 0,
                  onTap: () => _goToTab(0),
                ),
                GestureDetector(
                  onTap: () => _goToTab(1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: isDark
                          ? null
                          : const LinearGradient(
                              colors: [
                                SmartHomeColors.lightActiveTileStart,
                                SmartHomeColors.lightActiveTileEnd,
                              ],
                            ),
                      color: isDark
                          ? (_selectedIndex == 1
                              ? SmartHomeColors.darkLime
                              : SmartHomeColors.darkLavender)
                          : null,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: (isDark
                                  ? SmartHomeColors.darkLavender
                                  : SmartHomeColors.seedLight)
                              .withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Symbols.radar_rounded,
                          size: 20,
                          color: isDark
                              ? const Color(0xFF140F24)
                              : Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Pair',
                          style: textTheme.labelMedium?.copyWith(
                            color: isDark
                                ? const Color(0xFF140F24)
                                : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _FloatingNavItem(
                  icon: Symbols.auto_awesome_rounded,
                  label: 'Scenes',
                  selected: _selectedIndex == 2,
                  onTap: () => _goToTab(2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleHeaderButton extends StatelessWidget {
  const _CircleHeaderButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isDark ? SmartHomeColors.darkCard : Colors.white,
            shape: BoxShape.circle,
            boxShadow: isDark
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x0D0F172A),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
          ),
          child: Icon(icon, size: 19),
        ),
      ),
    );
  }
}

class _FloatingNavItem extends StatelessWidget {
  const _FloatingNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor =
        isDark ? SmartHomeColors.darkLavender : SmartHomeColors.seedLight;
    final inactiveColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              fill: selected ? 1 : 0,
              color: selected ? activeColor : inactiveColor,
            ),
            if (selected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: activeColor,
                      fontSize: 12.5,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
