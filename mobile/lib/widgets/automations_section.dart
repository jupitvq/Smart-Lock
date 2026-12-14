import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/automation_model.dart';
import '../models/lock_model.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';

class PadlockAutomationsSection extends StatefulWidget {
  const PadlockAutomationsSection({
    super.key,
    required this.lock,
    required this.lockService,
    required this.userId,
  });

  final SmartLock lock;
  final LockService lockService;
  final String? userId;

  @override
  State<PadlockAutomationsSection> createState() =>
      _PadlockAutomationsSectionState();
}

class _PadlockAutomationsSectionState extends State<PadlockAutomationsSection> {
  String? _busyRuleId;

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _toggleRule(LockAutomationRule rule, bool enabled) async {
    setState(() => _busyRuleId = rule.id);
    try {
      final next = widget.lock.automations
          .map((r) => r.id == rule.id ? r.copyWith(enabled: enabled) : r)
          .toList();
      await widget.lockService.updateLockConfig(
        lockId: widget.lock.id,
        automations: next,
      );
      _toast('${rule.name} ${enabled ? 'enabled' : 'paused'}');
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _busyRuleId = null);
    }
  }

  Future<void> _runRule(LockAutomationRule rule) async {
    final uid = widget.userId;
    if (uid == null || _busyRuleId != null) return;
    setState(() => _busyRuleId = rule.id);
    try {
      final res = await widget.lockService.executeAutomationRule(
        lock: widget.lock,
        rule: rule,
        userId: uid,
      );
      _toast(res.summary);
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _busyRuleId = null);
    }
  }

  Future<void> _deleteRule(LockAutomationRule rule) async {
    if (_busyRuleId != null) return;
    setState(() => _busyRuleId = rule.id);
    try {
      final next =
          widget.lock.automations.where((r) => r.id != rule.id).toList();
      await widget.lockService.updateLockConfig(
        lockId: widget.lock.id,
        automations: next,
      );
      _toast('Removed "${rule.name}"');
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _busyRuleId = null);
    }
  }

  Future<void> _applyPreset(AutomationPreset preset) async {
    if (_busyRuleId != null) return;
    setState(() => _busyRuleId = preset.id);
    try {
      final rule = LockAutomationRule(
        id: 'auto-${DateTime.now().millisecondsSinceEpoch}',
        name: preset.name,
        kind: preset.kind,
        enabled: true,
        days: List<String>.from(preset.days),
        timeMode: preset.timeMode,
        startTime: preset.startTime,
        endTime: preset.endTime,
        condition: preset.condition,
        action: preset.action,
        createdAt: DateTime.now().toIso8601String(),
      );
      await widget.lockService.updateLockConfig(
        lockId: widget.lock.id,
        automations: [...widget.lock.automations, rule],
      );
      _toast('Added "${preset.name}"');
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _busyRuleId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;
    final rules = widget.lock.automations;
    final enabledCount = rules.where((r) => r.enabled).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Icon(Symbols.auto_mode_rounded, size: 20, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Schedules & Automations',
                        style: textTheme.titleMedium),
                    Text(
                      '$enabledCount active · Auto-lock/unlock & IF-WHEN-THEN',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => showAutomationRuleBuilderSheet(
                  context: context,
                  locks: [widget.lock],
                  defaultLockId: widget.lock.id,
                  lockService: widget.lockService,
                ),
                icon: const Icon(Symbols.add_rounded, size: 17),
                label: const Text('Add'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Quick preset strip
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: kAutomationPresets.take(4).map((preset) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: Icon(Symbols.bolt_rounded, size: 15, color: accent),
                  label: Text(
                    preset.name,
                    style: textTheme.labelSmall?.copyWith(fontSize: 11.5),
                  ),
                  onPressed: _busyRuleId != null
                      ? null
                      : () => _applyPreset(preset),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),

        if (rules.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No schedules or IF-THEN rules yet. Tap a template above or press Add to schedule auto-lock/unlock.',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
          )
        else
          Column(
            children: rules.map((rule) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AutomationRuleCard(
                  lock: widget.lock,
                  rule: rule,
                  showLockHeader: false,
                  busy: _busyRuleId == rule.id,
                  onToggle: (v) => _toggleRule(rule, v),
                  onRunNow: () => _runRule(rule),
                  onDelete: () => _deleteRule(rule),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class AutomationRuleCard extends StatelessWidget {
  const AutomationRuleCard({
    super.key,
    required this.lock,
    required this.rule,
    required this.showLockHeader,
    required this.busy,
    required this.onToggle,
    required this.onRunNow,
    required this.onDelete,
  });

  final SmartLock lock;
  final LockAutomationRule rule;
  final bool showLockHeader;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onRunNow;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final eval = evaluateAutomationRule(rule, lock);

    final matchedBg = isDark
        ? SmartHomeColors.lockedDarkBg
        : SmartHomeColors.lockedLightBg;
    final matchedFg = isDark
        ? SmartHomeColors.lockedDarkFg
        : SmartHomeColors.lockedLightFg;
    final amberBg = isDark
        ? SmartHomeColors.unlockedDarkBg
        : SmartHomeColors.unlockedLightBg;
    final amberFg = isDark
        ? SmartHomeColors.unlockedDarkFg
        : SmartHomeColors.unlockedLightFg;
    final accent = isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;

    return Opacity(
      opacity: rule.enabled ? 1.0 : 0.68,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDark
                          ? SmartHomeColors.lockedTileDarkBg
                          : SmartHomeColors.lockedTileLightBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      rule.kind == AutomationKind.schedule
                          ? Symbols.schedule_rounded
                          : Symbols.auto_mode_rounded,
                      size: 19,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                rule.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    textTheme.titleSmall?.copyWith(fontSize: 13.5),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: eval.readyToTrigger
                                    ? matchedBg
                                    : (isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : SmartHomeColors.lightSubtleSurface),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                eval.readyToTrigger
                                    ? 'Matched'
                                    : (rule.enabled ? 'Armed' : 'Paused'),
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: eval.readyToTrigger
                                      ? matchedFg
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (showLockHeader)
                          Text(
                            '${lock.name} (${lock.serial}) · ${lock.zone}',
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
                  Switch(
                    value: rule.enabled,
                    onChanged: busy ? null : onToggle,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Visual IF · WHEN · THEN pill chain
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (rule.kind == AutomationKind.conditional &&
                      rule.condition != AutomationCondition.always)
                    _RulePill(
                      text: 'IF ${rule.condition.shortLabel}',
                      bg: amberBg,
                      fg: amberFg,
                    ),
                  _RulePill(
                    text:
                        '${rule.kind == AutomationKind.schedule ? 'EVERY' : 'WHEN'} ${formatTimeClause(rule)}',
                    bg: isDark
                        ? SmartHomeColors.lockedTileDarkBg
                        : SmartHomeColors.lockedTileLightBg,
                    fg: accent,
                  ),
                  _RulePill(
                    text: 'THEN ${rule.action.shortLabel}',
                    bg: matchedBg,
                    fg: matchedFg,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      rule.triggerCount > 0
                          ? '${eval.reason} · Ran ${rule.triggerCount}x'
                          : eval.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : onRunNow,
                    icon: busy
                        ? const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Symbols.play_arrow_rounded, size: 16),
                    label: const Text('Run Now'),
                  ),
                  IconButton(
                    tooltip: 'Delete rule',
                    onPressed: busy ? null : onDelete,
                    icon: Icon(
                      Symbols.delete_outline_rounded,
                      size: 18,
                      color: isDark
                          ? SmartHomeColors.dangerDarkFg
                          : SmartHomeColors.dangerLightFg,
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

class _RulePill extends StatelessWidget {
  const _RulePill({required this.text, required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
      ),
    );
  }
}

Future<void> showAutomationRuleBuilderSheet({
  required BuildContext context,
  required List<SmartLock> locks,
  required LockService lockService,
  String? defaultLockId,
}) async {
  if (locks.isEmpty) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AutomationRuleBuilderSheet(
      locks: locks,
      lockService: lockService,
      defaultLockId: defaultLockId,
    ),
  );
}

class _AutomationRuleBuilderSheet extends StatefulWidget {
  const _AutomationRuleBuilderSheet({
    required this.locks,
    required this.lockService,
    this.defaultLockId,
  });

  final List<SmartLock> locks;
  final LockService lockService;
  final String? defaultLockId;

  @override
  State<_AutomationRuleBuilderSheet> createState() =>
      _AutomationRuleBuilderSheetState();
}

class _AutomationRuleBuilderSheetState
    extends State<_AutomationRuleBuilderSheet> {
  final TextEditingController _nameController = TextEditingController();
  late String _lockId;
  AutomationKind _kind = AutomationKind.conditional;
  AutomationCondition _condition = AutomationCondition.isUnlocked;
  AutomationTimeMode _timeMode = AutomationTimeMode.timeWindow;
  TimeOfDay _startTime = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 6, minute: 0);
  List<String> _days = List<String>.from(kAllDays);
  AutomationAction _action = AutomationAction.lock;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _lockId = widget.defaultLockId ?? widget.locks.first.id;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String _formatTod(TimeOfDay tod) {
    final h = tod.hour.toString().padLeft(2, '0');
    final m = tod.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
    });
  }

  void _toggleDay(String day) {
    setState(() {
      if (_days.contains(day)) {
        if (_days.length > 1) _days = _days.where((d) => d != day).toList();
      } else {
        _days = kAllDays.where((d) => _days.contains(d) || d == day).toList();
      }
    });
  }

  LockAutomationRule _draftRule() {
    final effectiveCondition = _kind == AutomationKind.schedule
        ? AutomationCondition.always
        : _condition;
    final effectiveTimeMode = _kind == AutomationKind.schedule
        ? AutomationTimeMode.atTime
        : _timeMode;
    final start = _formatTod(_startTime);
    final end = _formatTod(_endTime);
    final trimmedName = _nameController.text.trim();
    final autoName = trimmedName.isNotEmpty
        ? trimmedName
        : (_kind == AutomationKind.schedule
            ? '${_action.shortLabel} @ $start'
            : 'IF ${effectiveCondition.shortLabel} → ${_action.shortLabel}');

    return LockAutomationRule(
      id: 'auto-${DateTime.now().millisecondsSinceEpoch}',
      name: autoName,
      kind: _kind,
      enabled: true,
      days: _days,
      timeMode: effectiveTimeMode,
      startTime: start,
      endTime: effectiveTimeMode == AutomationTimeMode.timeWindow ? end : null,
      condition: effectiveCondition,
      action: _action,
      createdAt: DateTime.now().toIso8601String(),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final target = widget.locks.firstWhere(
      (l) => l.id == _lockId,
      orElse: () => widget.locks.first,
    );
    final rule = _draftRule();
    setState(() => _saving = true);
    try {
      await widget.lockService.updateLockConfig(
        lockId: target.id,
        automations: [...target.automations, rule],
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved "${rule.name}" on ${target.name}'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeFirestoreError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;
    final preview = describeAutomationRule(_draftRule());

    final conditionalOptions = AutomationCondition.values
        .where((c) => c != AutomationCondition.always)
        .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          4,
          18,
          MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Create Automation', style: textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Schedule auto-lock/unlock or define an IF X at time Y THEN Z rule.',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),

              // Kind SegmentedButton
              SegmentedButton<AutomationKind>(
                segments: const [
                  ButtonSegment(
                    value: AutomationKind.schedule,
                    label: Text('Schedule'),
                    icon: Icon(Symbols.schedule_rounded, size: 17),
                  ),
                  ButtonSegment(
                    value: AutomationKind.conditional,
                    label: Text('IF · WHEN · THEN'),
                    icon: Icon(Symbols.auto_mode_rounded, size: 17),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (set) {
                  final next = set.first;
                  setState(() {
                    _kind = next;
                    if (next == AutomationKind.schedule) {
                      _timeMode = AutomationTimeMode.atTime;
                    } else {
                      _timeMode = AutomationTimeMode.timeWindow;
                    }
                  });
                },
              ),
              const SizedBox(height: 14),

              // Padlock selector when picking across fleet
              if (widget.defaultLockId == null && widget.locks.length > 1) ...[
                Text('Target Padlock', style: textTheme.labelLarge),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.locks.map((l) {
                    return ChoiceChip(
                      label: Text(l.name),
                      selected: _lockId == l.id,
                      onSelected: (_) => setState(() => _lockId = l.id),
                      visualDensity: VisualDensity.compact,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],

              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Rule Name (optional)',
                  hintText: _kind == AutomationKind.schedule
                      ? 'e.g., Morning Shift Auto-Unlock'
                      : 'e.g., Night Lockout Guard',
                ),
              ),
              const SizedBox(height: 14),

              // IF Condition (Conditional mode)
              if (_kind == AutomationKind.conditional) ...[
                Text('IF Condition (X)', style: textTheme.labelLarge),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: conditionalOptions.map((c) {
                    return ChoiceChip(
                      label: Text(c.shortLabel),
                      selected: _condition == c,
                      onSelected: (_) => setState(() => _condition = c),
                      visualDensity: VisualDensity.compact,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
              ],

              // WHEN Time & Days (Y)
              Text('WHEN Schedule (Y)', style: textTheme.labelLarge),
              const SizedBox(height: 6),
              if (_kind == AutomationKind.conditional) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: AutomationTimeMode.values.map((m) {
                    return ChoiceChip(
                      label: Text(m.label),
                      selected: _timeMode == m,
                      onSelected: (_) => setState(() => _timeMode = m),
                      visualDensity: VisualDensity.compact,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],

              if (_kind == AutomationKind.schedule ||
                  _timeMode != AutomationTimeMode.anytime) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickTime(isStart: true),
                        icon: const Icon(Symbols.schedule_rounded, size: 17),
                        label: Text(
                          _kind == AutomationKind.conditional &&
                                  _timeMode == AutomationTimeMode.timeWindow
                              ? 'From ${_formatTod(_startTime)}'
                              : 'At ${_formatTod(_startTime)}',
                        ),
                      ),
                    ),
                    if (_kind == AutomationKind.conditional &&
                        _timeMode == AutomationTimeMode.timeWindow) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isStart: false),
                          icon: const Icon(Symbols.schedule_rounded, size: 17),
                          label: Text('Until ${_formatTod(_endTime)}'),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
              ],

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Days', style: textTheme.bodySmall),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () =>
                            setState(() => _days = List<String>.from(kAllDays)),
                        child: const Text('Daily'),
                      ),
                      TextButton(
                        onPressed: () => setState(
                            () => _days = List<String>.from(kWeekdays)),
                        child: const Text('Weekdays'),
                      ),
                      TextButton(
                        onPressed: () => setState(
                            () => _days = List<String>.from(kWeekends)),
                        child: const Text('Weekends'),
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kAllDays.map((d) {
                  final active = _days.contains(d);
                  return FilterChip(
                    label: Text(d),
                    selected: active,
                    onSelected: (_) => _toggleDay(d),
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // THEN Action (Z)
              Text('THEN Action (Z)', style: textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: AutomationAction.values.map((a) {
                  return ChoiceChip(
                    label: Text(a.label),
                    selected: _action == a,
                    onSelected: (_) => setState(() => _action = a),
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Preview Box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? SmartHomeColors.lockedTileDarkBg
                      : SmartHomeColors.lockedTileLightBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark
                        ? SmartHomeColors.lockedTileDarkBorder
                        : SmartHomeColors.lockedTileLightBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Symbols.auto_awesome_rounded,
                            size: 15, color: accent),
                        const SizedBox(width: 6),
                        Text(
                          'Rule Preview',
                          style: textTheme.labelSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      preview,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Automation'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
