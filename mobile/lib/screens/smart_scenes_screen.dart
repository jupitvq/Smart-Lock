import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/automation_model.dart';
import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/automations_section.dart';
import '../widgets/skeleton_views.dart';
import '../widgets/state_views.dart';

enum _AutoTabView { rules, scenes }

enum _RuleFilter { all, schedule, conditional, matched }

class SmartScenesScreen extends StatefulWidget {
  const SmartScenesScreen({
    super.key,
    required this.authService,
    required this.lockService,
    required this.snapshot,
    required this.onRetry,
  });

  final AuthService authService;
  final LockService lockService;
  final AsyncSnapshot<LockSnapshotData> snapshot;
  final VoidCallback onRetry;

  @override
  State<SmartScenesScreen> createState() => _SmartScenesScreenState();
}

class _SmartScenesScreenState extends State<SmartScenesScreen> {
  _AutoTabView _view = _AutoTabView.rules;
  _RuleFilter _ruleFilter = _RuleFilter.all;
  String? _runningScene;
  String? _busyKey;
  bool _evaluating = false;

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleRule(
    SmartLock lock,
    LockAutomationRule rule,
    bool enabled,
  ) async {
    final key = '${lock.id}:${rule.id}';
    setState(() => _busyKey = key);
    try {
      final next = lock.automations
          .map((r) => r.id == rule.id ? r.copyWith(enabled: enabled) : r)
          .toList();
      await widget.lockService.updateLockConfig(
        lockId: lock.id,
        automations: next,
      );
      _toast('${rule.name} ${enabled ? 'enabled' : 'paused'}');
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _runRule(SmartLock lock, LockAutomationRule rule) async {
    final uid = widget.authService.currentUser?.uid;
    if (uid == null) return;
    final key = '${lock.id}:${rule.id}';
    setState(() => _busyKey = key);
    try {
      final res = await widget.lockService.executeAutomationRule(
        lock: lock,
        rule: rule,
        userId: uid,
      );
      _toast(res.summary);
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _deleteRule(SmartLock lock, LockAutomationRule rule) async {
    final key = '${lock.id}:${rule.id}';
    setState(() => _busyKey = key);
    try {
      final next = lock.automations.where((r) => r.id != rule.id).toList();
      await widget.lockService.updateLockConfig(
        lockId: lock.id,
        automations: next,
      );
      _toast('Deleted "${rule.name}"');
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _evaluateMatching(List<SmartLock> locks) async {
    final uid = widget.authService.currentUser?.uid;
    if (uid == null || _evaluating) return;
    setState(() => _evaluating = true);
    try {
      final now = DateTime.now();
      int ran = 0;
      for (final lock in locks) {
        for (final rule in lock.automations) {
          final eval = evaluateAutomationRule(rule, lock, now: now);
          if (!eval.readyToTrigger) continue;
          if (rule.action == AutomationAction.lock && lock.isLocked) continue;
          if (rule.action == AutomationAction.unlock && !lock.isLocked) {
            continue;
          }
          final res = await widget.lockService.executeAutomationRule(
            lock: lock,
            rule: rule,
            userId: uid,
          );
          if (res.executed) ran += 1;
        }
      }
      _toast(
        ran == 0
            ? 'No enabled rules need execution right now. Use "Run Now" on any rule to test.'
            : 'Executed $ran matching ${ran == 1 ? 'automation' : 'automations'}.',
      );
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _evaluating = false);
    }
  }

  Future<void> _runAwayMode(List<SmartLock> locks) async {
    final uid = widget.authService.currentUser?.uid;
    if (uid == null || _runningScene != null) return;
    setState(() => _runningScene = 'away');
    try {
      final count = await widget.lockService.lockAllUnlocked(
        locks: locks,
        userId: uid,
      );
      _toast(
        count == 0
            ? 'Site Lockdown active — all padlocks were already locked.'
            : 'Site Lockdown complete — locked $count open ${count == 1 ? 'padlock' : 'padlocks'}!',
      );
    } catch (e) {
      _toast(describeFirestoreError(e));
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
      _toast(
        'After-Hours Guard armed across ${locks.length} padlocks (15s Auto-Relock + Tamper Sirens ON).',
      );
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _runningScene = null);
    }
  }

  Future<void> _runRotateGuestPins(List<SmartLock> locks) async {
    if (_runningScene != null) return;
    final pinLocks =
        locks.where((l) => l.supports(LockCapability.guestPin)).toList();
    if (pinLocks.isEmpty) {
      _toast('No PIN-capable padlocks paired yet.');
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
      _toast(
        'Rotated temporary courier/access PINs on ${pinLocks.length} ${pinLocks.length == 1 ? 'padlock' : 'padlocks'}.',
      );
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _runningScene = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;
    final snapshot = widget.snapshot;

    if (snapshot.hasError) {
      return ErrorStateView(
        title: 'Automations unavailable',
        message: describeFirestoreError(snapshot.error!),
        isNetworkError: isLikelyNetworkError(snapshot.error!),
        onRetry: widget.onRetry,
      );
    }
    if (!snapshot.hasData) {
      return const AutomationsSkeleton();
    }

    final locks = snapshot.data!.locks;
    final allRows = <({SmartLock lock, LockAutomationRule rule})>[];
    for (final lock in locks) {
      for (final rule in lock.automations) {
        allRows.add((lock: lock, rule: rule));
      }
    }

    final now = DateTime.now();
    final activeCount = allRows.where((r) => r.rule.enabled).length;
    final matchedCount = allRows
        .where((r) => evaluateAutomationRule(r.rule, r.lock, now: now).readyToTrigger)
        .length;
    final totalRuns = allRows.fold<int>(0, (acc, r) => acc + r.rule.triggerCount);

    final filteredRows = allRows.where((entry) {
      return switch (_ruleFilter) {
        _RuleFilter.all => true,
        _RuleFilter.schedule => entry.rule.kind == AutomationKind.schedule,
        _RuleFilter.conditional => entry.rule.kind == AutomationKind.conditional,
        _RuleFilter.matched =>
          evaluateAutomationRule(entry.rule, entry.lock, now: now).readyToTrigger,
      };
    }).toList();

    final avgBattery = locks.isEmpty
        ? 0
        : (locks.map((l) => l.battery).reduce((a, b) => a + b) / locks.length)
            .round();
    final unlockedCount = locks.where((l) => !l.isLocked).length;
    final pinCapableCount =
        locks.where((l) => l.supports(LockCapability.guestPin)).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        SegmentedButton<_AutoTabView>(
          segments: [
            ButtonSegment(
              value: _AutoTabView.rules,
              label: Text('Schedules & IF-THEN ($activeCount)'),
              icon: const Icon(Symbols.auto_mode_rounded, size: 17),
            ),
            const ButtonSegment(
              value: _AutoTabView.scenes,
              label: Text('Quick Scenes'),
              icon: Icon(Symbols.bolt_rounded, size: 17),
            ),
          ],
          selected: {_view},
          onSelectionChanged: (set) => setState(() => _view = set.first),
        ),
        const SizedBox(height: 14),

        if (_view == _AutoTabView.rules) ...[
          // Summary Strip
          Row(
            children: [
              Expanded(
                child: _AutoSummaryPill(
                  label: 'Active',
                  value: '$activeCount',
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AutoSummaryPill(
                  label: 'Matched',
                  value: '$matchedCount',
                  color: isDark
                      ? SmartHomeColors.lockedDarkFg
                      : SmartHomeColors.lockedLightFg,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AutoSummaryPill(
                  label: 'Runs',
                  value: '$totalRuns',
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Action Row
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: locks.isEmpty
                      ? null
                      : () => showAutomationRuleBuilderSheet(
                            context: context,
                            locks: locks,
                            lockService: widget.lockService,
                          ),
                  icon: const Icon(Symbols.add_rounded, size: 18),
                  label: const Text('New Rule'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: (locks.isEmpty || _evaluating)
                      ? null
                      : () => _evaluateMatching(locks),
                  icon: _evaluating
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Symbols.play_circle_rounded, size: 18),
                  label: const Text('Run Matching'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('All (${allRows.length})'),
                  selected: _ruleFilter == _RuleFilter.all,
                  onSelected: (_) =>
                      setState(() => _ruleFilter = _RuleFilter.all),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('Schedules'),
                  selected: _ruleFilter == _RuleFilter.schedule,
                  onSelected: (_) =>
                      setState(() => _ruleFilter = _RuleFilter.schedule),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('IF-THEN'),
                  selected: _ruleFilter == _RuleFilter.conditional,
                  onSelected: (_) =>
                      setState(() => _ruleFilter = _RuleFilter.conditional),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text('Matched ($matchedCount)'),
                  selected: _ruleFilter == _RuleFilter.matched,
                  onSelected: (_) =>
                      setState(() => _ruleFilter = _RuleFilter.matched),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (filteredRows.isEmpty)
            Card(
              child: EmptyStateView(
                icon: Symbols.auto_mode_rounded,
                title: allRows.isEmpty
                    ? 'No automations yet'
                    : 'No rules match this filter',
                subtitle: allRows.isEmpty
                    ? 'Tap "New Rule" to schedule auto-lock/unlock or set an IF-WHEN-THEN trigger.'
                    : 'Switch filter tabs to view your other schedules and rules.',
              ),
            )
          else
            ...filteredRows.map((entry) {
              final key = '${entry.lock.id}:${entry.rule.id}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AutomationRuleCard(
                  lock: entry.lock,
                  rule: entry.rule,
                  showLockHeader: true,
                  busy: _busyKey == key,
                  onToggle: (v) => _toggleRule(entry.lock, entry.rule, v),
                  onRunNow: () => _runRule(entry.lock, entry.rule),
                  onDelete: () => _deleteRule(entry.lock, entry.rule),
                ),
              );
            }),
        ] else ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'One-Tap Fleet Scenes',
              style: textTheme.titleSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          _SceneCard(
            icon: Symbols.shield_lock_rounded,
            title: 'Site Lockdown · Lock All',
            subtitle: unlockedCount == 0
                ? 'All ${locks.length} padlocks are already locked'
                : 'Lock $unlockedCount open ${unlockedCount == 1 ? 'padlock' : 'padlocks'} in one batched write',
            tintBg: isDark
                ? SmartHomeColors.lockedDarkBg
                : SmartHomeColors.lockedLightBg,
            tintFg: isDark
                ? SmartHomeColors.lockedDarkFg
                : SmartHomeColors.lockedLightFg,
            running: _runningScene == 'away',
            actionLabel: 'Lock All',
            onTap: locks.isEmpty ? null : () => _runAwayMode(locks),
          ),
          const SizedBox(height: 12),
          _SceneCard(
            icon: Symbols.bedtime_rounded,
            title: 'After-Hours Guard',
            subtitle:
                'Set 15s Auto-Relock and arm shackle tamper sirens across compatible padlocks',
            tintBg: colorScheme.primaryContainer.withValues(alpha: 0.7),
            tintFg: colorScheme.onPrimaryContainer,
            running: _runningScene == 'night',
            actionLabel: 'Arm',
            onTap: locks.isEmpty ? null : () => _runNightGuard(locks),
          ),
          const SizedBox(height: 12),
          _SceneCard(
            icon: Symbols.pin_rounded,
            title: 'Rotate Courier Access PINs',
            subtitle:
                'Refresh 6-digit temporary OTP codes on $pinCapableCount keypad-enabled ${pinCapableCount == 1 ? 'padlock' : 'padlocks'}',
            tintBg: isDark
                ? SmartHomeColors.unlockedDarkBg
                : SmartHomeColors.unlockedLightBg,
            tintFg: isDark
                ? SmartHomeColors.unlockedDarkFg
                : SmartHomeColors.unlockedLightFg,
            running: _runningScene == 'pins',
            actionLabel: 'Rotate',
            onTap:
                pinCapableCount == 0 ? null : () => _runRotateGuestPins(locks),
          ),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Padlock Fleet Telemetry',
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
                        'Hardware Fleet Breakdown',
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
                      final count = locks.where((l) => l.model == model).length;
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
      ],
    );
  }
}

class _AutoSummaryPill extends StatelessWidget {
  const _AutoSummaryPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? SmartHomeColors.darkCard : SmartHomeColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 11,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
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
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colorScheme.primary),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
              Text(value, style: textTheme.titleSmall),
            ],
          ),
        ],
      ),
    );
  }
}
