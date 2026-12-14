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

  void _goToTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final title = switch (_selectedIndex) {
      0 => 'Smart Locks',
      1 => 'Auto-Pair Radar',
      _ => 'Scenes & Hub',
    };

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 70,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Symbols.home_iot_device_rounded,
                  size: 15,
                  fill: 1,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 5),
                Text(
                  widget.useEmulator
                      ? 'My Smart Home · Local Emulator'
                      : 'My Smart Home',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            Text(title),
          ],
        ),
        actions: [
          IconButton.filledTonal(
            tooltip: 'Toggle theme',
            onPressed: () => widget.themeController.toggle(brightness),
            icon: Icon(
              brightness == Brightness.dark
                  ? Symbols.light_mode_rounded
                  : Symbols.dark_mode_rounded,
              size: 20,
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filledTonal(
              tooltip: 'Sign out',
              onPressed: () => widget.authService.signOut(),
              icon: const Icon(Symbols.logout_rounded, size: 20),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          LockListScreen(
            authService: widget.authService,
            lockService: widget.lockService,
            onOpenAutoPair: () => _goToTab(1),
          ),
          AutoPairScreen(
            lockService: widget.lockService,
            onPairedSuccess: () => _goToTab(0),
          ),
          SmartScenesScreen(
            authService: widget.authService,
            lockService: widget.lockService,
          ),
        ],
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () => _goToTab(1),
              icon: const Icon(Symbols.radar_rounded),
              label: const Text('Auto-Pair'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _goToTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Symbols.home_rounded),
            selectedIcon: Icon(Symbols.home_rounded, fill: 1),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Symbols.radar_rounded),
            selectedIcon: Icon(Symbols.radar_rounded, fill: 1),
            label: 'Auto-Pair',
          ),
          NavigationDestination(
            icon: Icon(Symbols.auto_awesome_rounded),
            selectedIcon: Icon(Symbols.auto_awesome_rounded, fill: 1),
            label: 'Scenes',
          ),
        ],
      ),
    );
  }
}
