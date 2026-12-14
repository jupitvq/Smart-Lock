import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_views.dart';

class SmartScenesScreen extends StatefulWidget {
  const SmartScenesScreen({
    super.key,
    required this.authService,
    required this.lockService,
  });

  final AuthService authService;
  final LockService lockService;

  @override
  State<SmartScenesScreen> createState() => _SmartScenesScreenState();
}

class _SmartScenesScreenState extends State<SmartScenesScreen> {
  String? _runningScene;

  Future<void> _runAwayMode(List<SmartLock> locks) async {
    final uid = widget.authService.currentUser?.uid;
    if (uid == null || _runningScene != null) return;
    setState(() => _runningScene = 'away');
    try {
      final count = await widget.lockService.lockAllUnlocked(
        locks: locks,
        userId: uid,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              count == 0
                  ? 'Away Mode active — all padlocks were already locked.'
                  : 'Away Mode activated — locked $count unlocked ${count == 1 ? 'padlock' : 'padlocks'}!',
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
      if (mounted) setState(() => _runningScene = null);
    }
  }

  Future<void> _runNightGuard(List<SmartLock> locks) async {
    if (_runningScene != null) return;
    setState(() => _runningScene = 'night');
    try {
      for (final lock in locks) {
        await widget.lockService.updateLockFeatures(
          lockId: lock.id,
          features: lock.features.copyWith(
            autoLockEnabled: true,
            autoLockSeconds: 15,
            tamperAlarmEnabled: lock.supports(LockCapability.tamperAlarm)
                ? true
                : lock.features.tamperAlarmEnabled,
          ),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Night Guard armed across ${locks.length} padlocks (15s Auto-Lock + Tamper Sirens ON).',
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
      if (mounted) setState(() => _runningScene = null);
    }
  }

  Future<void> _runRotateGuestPins(List<SmartLock> locks) async {
    if (_runningScene != null) return;
    final pinLocks =
        locks.where((l) => l.supports(LockCapability.guestPin)).toList();
    if (pinLocks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No Guest-PIN capable locks paired yet.'),
        ),
      );
      return;
    }

    setState(() => _runningScene = 'pins');
    try {
      for (final lock in pinLocks) {
        await widget.lockService.updateLockFeatures(
          lockId: lock.id,
          features: lock.features,
          guestPin: generateGuestOtpPin(),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Rotated temporary Guest OTP PINs on ${pinLocks.length} ${pinLocks.length == 1 ? 'lock' : 'locks'}.',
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
      if (mounted) setState(() => _runningScene = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<LockSnapshotData>(
      stream: widget.lockService.watchLocks(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorStateView(
            title: 'Scenes unavailable',
            message: describeFirestoreError(snapshot.error!),
            isNetworkError: isLikelyNetworkError(snapshot.error!),
          );
        }
        if (!snapshot.hasData) {
          return const LoadingStateView(message: 'Loading smart home hub...');
        }

        final locks = snapshot.data!.locks;
        final avgBattery = locks.isEmpty
            ? 0
            : (locks.map((l) => l.battery).reduce((a, b) => a + b) /
                    locks.length)
                .round();
        final unlockedCount = locks.where((l) => !l.isLocked).length;
        final pinCapableCount =
            locks.where((l) => l.supports(LockCapability.guestPin)).length;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(
                'One-Tap Security Automations',
                style: textTheme.titleSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),

            _SceneCard(
              icon: Symbols.shield_lock_rounded,
              title: 'Away Mode · Lock Everything',
              subtitle: unlockedCount == 0
                  ? 'All ${locks.length} padlocks are currently locked'
                  : 'Lock $unlockedCount open ${unlockedCount == 1 ? 'padlock' : 'padlocks'} in one atomic command',
              tintBg: isDark
                  ? SmartHomeColors.lockedDarkBg
                  : SmartHomeColors.lockedLightBg,
              tintFg: isDark
                  ? SmartHomeColors.lockedDarkFg
                  : SmartHomeColors.lockedLightFg,
              running: _runningScene == 'away',
              actionLabel: 'Activate',
              onTap: locks.isEmpty ? null : () => _runAwayMode(locks),
            ),
            const SizedBox(height: 12),

            _SceneCard(
              icon: Symbols.bedtime_rounded,
              title: 'Night Guard Protocol',
              subtitle:
                  'Set 15s Auto-Lock and arm Tamper / Seismic sirens on all compatible locks',
              tintBg: colorScheme.primaryContainer.withValues(alpha: 0.7),
              tintFg: colorScheme.onPrimaryContainer,
              running: _runningScene == 'night',
              actionLabel: 'Arm Night',
              onTap: locks.isEmpty ? null : () => _runNightGuard(locks),
            ),
            const SizedBox(height: 12),

            _SceneCard(
              icon: Symbols.pin_rounded,
              title: 'Rotate Guest Delivery PINs',
              subtitle:
                  'Refresh 6-digit temporary OTP codes on $pinCapableCount keypad-enabled ${pinCapableCount == 1 ? 'lock' : 'locks'}',
              tintBg: isDark
                  ? SmartHomeColors.unlockedDarkBg
                  : SmartHomeColors.unlockedLightBg,
              tintFg: isDark
                  ? SmartHomeColors.unlockedDarkFg
                  : SmartHomeColors.unlockedLightFg,
              running: _runningScene == 'pins',
              actionLabel: 'Rotate',
              onTap: pinCapableCount == 0
                  ? null
                  : () => _runRotateGuestPins(locks),
            ),
            const SizedBox(height: 22),

            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(
                'Smart Home Telemetry',
                style: textTheme.titleSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Symbols.hub_rounded,
                          color: colorScheme.primary,
                          fill: 1,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Connected Mesh Overview',
                          style: textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _TelemetryMetric(
                            label: 'Avg Battery',
                            value: '$avgBattery%',
                            icon: Symbols.battery_charging_full_rounded,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _TelemetryMetric(
                            label: 'Encryption',
                            value: 'AES-256',
                            icon: Symbols.verified_user_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: LockModelType.values.map((model) {
                        final count =
                            locks.where((l) => l.model == model).length;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${model.displayName}: $count',
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tintBg,
    required this.tintFg,
    required this.running,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color tintBg;
  final Color tintFg;
  final bool running;
  final String actionLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: tintBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, color: tintFg, fill: 1, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.tonal(
              onPressed: running ? null : onTap,
              child: running
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _TelemetryMetric extends StatelessWidget {
  const _TelemetryMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colorScheme.primary),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
              Text(value, style: textTheme.titleMedium),
            ],
          ),
        ],
      ),
    );
  }
}
