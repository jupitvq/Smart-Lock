import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/activity_model.dart';
import '../models/lock_model.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import 'state_views.dart';

enum _ActionFilter { all, locked, unlocked }

enum _TriggerFilter { all, manual, automated, hardware }

enum _RangeFilter { all, last24h, last7d }

class RecentActivitySection extends StatefulWidget {
  const RecentActivitySection({
    super.key,
    required this.activitiesStream,
    required this.currentUid,
    required this.onRetry,
  });

  final Stream<List<LockActivity>> activitiesStream;
  final String? currentUid;
  final VoidCallback onRetry;

  @override
  State<RecentActivitySection> createState() => _RecentActivitySectionState();
}

class _RecentActivitySectionState extends State<RecentActivitySection> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _ActionFilter _actionFilter = _ActionFilter.all;
  _TriggerFilter _triggerFilter = _TriggerFilter.all;
  _RangeFilter _rangeFilter = _RangeFilter.all;
  DateTimeRange? _calendarRange;
  ActivitySortOrder _sortOrder = ActivitySortOrder.newestFirst;
  bool _showAll = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _actionFilter = _ActionFilter.all;
      _triggerFilter = _TriggerFilter.all;
      _rangeFilter = _RangeFilter.all;
      _calendarRange = null;
      _sortOrder = ActivitySortOrder.newestFirst;
    });
  }

  bool get _hasActiveFilters =>
      _query.isNotEmpty ||
      _actionFilter != _ActionFilter.all ||
      _triggerFilter != _TriggerFilter.all ||
      _rangeFilter != _RangeFilter.all ||
      _calendarRange != null ||
      _sortOrder != ActivitySortOrder.newestFirst;

  Future<void> _openCalendarPicker() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _calendarRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 6)),
            end: now,
          ),
      helpText: 'Filter activity by calendar date',
      saveText: 'Apply',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _calendarRange = picked;
      _rangeFilter = _RangeFilter.all;
    });
  }

  String _formatCalendarRangeLabel(DateTimeRange range) {
    final sameDay = range.start.year == range.end.year &&
        range.start.month == range.end.month &&
        range.start.day == range.end.day;
    final fmt = DateFormat.MMMd();
    if (sameDay) return fmt.format(range.start);
    return '${fmt.format(range.start)} – ${fmt.format(range.end)}';
  }

  IconData _methodIcon(ActivityMethod method) {
    return switch (method) {
      ActivityMethod.schedule => Symbols.schedule_rounded,
      ActivityMethod.automation => Symbols.auto_mode_rounded,
      ActivityMethod.uwb => Symbols.sensors_rounded,
      ActivityMethod.biometric => Symbols.fingerprint_rounded,
      ActivityMethod.nfc => Symbols.nfc_rounded,
      ActivityMethod.pin => Symbols.pin_rounded,
      ActivityMethod.manual => Symbols.touch_app_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;

    return StreamBuilder<List<LockActivity>>(
      stream: widget.activitiesStream,
      builder: (context, snapshot) {
        final rawItems = snapshot.data ?? const <LockActivity>[];

        final now = DateTime.now();
        final q = _query.trim().toLowerCase();

        final dateScoped = _calendarRange != null
            ? filterActivitiesByDateRange(
                rawItems,
                _calendarRange!.start,
                _calendarRange!.end,
              )
            : rawItems;

        final filtered = dateScoped.where((item) {
          if (_actionFilter == _ActionFilter.locked &&
              item.action != LockStatus.locked) {
            return false;
          }
          if (_actionFilter == _ActionFilter.unlocked &&
              item.action != LockStatus.unlocked) {
            return false;
          }
          if (_triggerFilter == _TriggerFilter.manual &&
              item.method != ActivityMethod.manual) {
            return false;
          }
          if (_triggerFilter == _TriggerFilter.automated &&
              !item.method.isAutomated) {
            return false;
          }
          if (_triggerFilter == _TriggerFilter.hardware &&
              !item.method.isHardware) {
            return false;
          }
          if (_calendarRange == null &&
              _rangeFilter != _RangeFilter.all &&
              item.createdAt != null) {
            final diff = now.difference(item.createdAt!);
            if (_rangeFilter == _RangeFilter.last24h && diff.inHours > 24) {
              return false;
            }
            if (_rangeFilter == _RangeFilter.last7d && diff.inDays > 7) {
              return false;
            }
          }
          if (q.isNotEmpty) {
            final hay = [
              item.action.value,
              item.by,
              item.actorName ?? '',
              item.note ?? '',
              item.ruleName ?? '',
              item.method.label,
              item.source.label,
            ].join(' ').toLowerCase();
            if (!hay.contains(q)) return false;
          }
          return true;
        }).toList();

        final sorted = sortActivities(
          filtered,
          _sortOrder,
          currentUid: widget.currentUid,
        );
        final visible = _showAll ? sorted : sorted.take(10).toList();

        final lockedCount =
            rawItems.where((a) => a.action == LockStatus.locked).length;
        final unlockedCount = rawItems.length - lockedCount;
        final automatedCount =
            rawItems.where((a) => a.method.isAutomated).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header + Sort Dropdown
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Icon(Symbols.history_rounded, size: 20, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Recent Activity', style: textTheme.titleMedium),
                        if (rawItems.isNotEmpty)
                          Text(
                            'Showing ${visible.length} of ${sorted.length} · ${_sortOrder.label}',
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Material 3 Calendar Date Range Picker button
                  InkWell(
                    onTap: _openCalendarPicker,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _calendarRange != null
                            ? accent
                            : (isDark
                                ? SmartHomeColors.darkCard
                                : SmartHomeColors.lightSurface),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _calendarRange != null ? accent : borderColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Symbols.calendar_month_rounded,
                            size: 15,
                            color: _calendarRange != null
                                ? (isDark
                                    ? const Color(0xFF0F1117)
                                    : Colors.white)
                                : accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _calendarRange != null
                                ? _formatCalendarRangeLabel(_calendarRange!)
                                : 'Calendar',
                            style: textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: _calendarRange != null
                                  ? (isDark
                                      ? const Color(0xFF0F1117)
                                      : Colors.white)
                                  : accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  PopupMenuButton<ActivitySortOrder>(
                    tooltip: 'Sort activity',
                    initialValue: _sortOrder,
                    onSelected: (next) => setState(() => _sortOrder = next),
                    itemBuilder: (context) => ActivitySortOrder.values
                        .map(
                          (order) => PopupMenuItem<ActivitySortOrder>(
                            value: order,
                            child: Row(
                              children: [
                                Icon(
                                  _sortOrder == order
                                      ? Symbols.check_rounded
                                      : Symbols.swap_vert_rounded,
                                  size: 16,
                                  color: _sortOrder == order
                                      ? accent
                                      : colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Text(order.label),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? SmartHomeColors.darkCard
                            : SmartHomeColors.lightSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Symbols.swap_vert_rounded,
                              size: 15, color: accent),
                          const SizedBox(width: 4),
                          Text(
                            'Sort',
                            style: textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            if (snapshot.hasError)
              Card(
                child: ErrorStateView(
                  title: 'Could not load activity',
                  message: describeFirestoreError(snapshot.error!),
                  isNetworkError: isLikelyNetworkError(snapshot.error!),
                  onRetry: widget.onRetry,
                ),
              )
            else if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData)
              const Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: LoadingStateView(
                    message: 'Loading recent activity...',
                  ),
                ),
              )
            else if (rawItems.isEmpty)
              const Card(
                child: EmptyStateView(
                  icon: Symbols.history_rounded,
                  title: 'No activity yet',
                  subtitle:
                      'Lock, unlock, or run an automation to record events here.',
                ),
              )
            else ...[
              // 4-tile compact summary strip
              Row(
                children: [
                  Expanded(
                    child: _StatMiniTile(
                      label: 'Total',
                      value: '${rawItems.length}',
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatMiniTile(
                      label: 'Locked',
                      value: '$lockedCount',
                      color: isDark
                          ? SmartHomeColors.lockedDarkFg
                          : SmartHomeColors.lockedLightFg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatMiniTile(
                      label: 'Open',
                      value: '$unlockedCount',
                      color: isDark
                          ? SmartHomeColors.unlockedDarkFg
                          : SmartHomeColors.unlockedLightFg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatMiniTile(
                      label: 'Auto',
                      value: '$automatedCount',
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Search input
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                style: textTheme.bodySmall?.copyWith(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search actor, method, rule, or note...',
                  isDense: true,
                  prefixIcon: const Icon(Symbols.search_rounded, size: 18),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Symbols.close_rounded, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 8),

              // Filter Chips row (Action + Trigger + Time + Reset)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChipBtn(
                      label: 'All',
                      selected: _actionFilter == _ActionFilter.all,
                      onTap: () =>
                          setState(() => _actionFilter = _ActionFilter.all),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipBtn(
                      label: 'Locked',
                      selected: _actionFilter == _ActionFilter.locked,
                      onTap: () =>
                          setState(() => _actionFilter = _ActionFilter.locked),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipBtn(
                      label: 'Unlocked',
                      selected: _actionFilter == _ActionFilter.unlocked,
                      onTap: () => setState(
                          () => _actionFilter = _ActionFilter.unlocked),
                    ),
                    const SizedBox(width: 10),
                    _FilterChipBtn(
                      label: 'Manual',
                      selected: _triggerFilter == _TriggerFilter.manual,
                      onTap: () => setState(
                        () => _triggerFilter =
                            _triggerFilter == _TriggerFilter.manual
                                ? _TriggerFilter.all
                                : _TriggerFilter.manual,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipBtn(
                      label: 'Auto',
                      selected: _triggerFilter == _TriggerFilter.automated,
                      onTap: () => setState(
                        () => _triggerFilter =
                            _triggerFilter == _TriggerFilter.automated
                                ? _TriggerFilter.all
                                : _TriggerFilter.automated,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipBtn(
                      label: 'Hardware',
                      selected: _triggerFilter == _TriggerFilter.hardware,
                      onTap: () => setState(
                        () => _triggerFilter =
                            _triggerFilter == _TriggerFilter.hardware
                                ? _TriggerFilter.all
                                : _TriggerFilter.hardware,
                      ),
                    ),
                    const SizedBox(width: 10),
                    _FilterChipBtn(
                      label: '24h',
                      selected: _calendarRange == null &&
                          _rangeFilter == _RangeFilter.last24h,
                      onTap: () => setState(() {
                        _calendarRange = null;
                        _rangeFilter = _rangeFilter == _RangeFilter.last24h
                            ? _RangeFilter.all
                            : _RangeFilter.last24h;
                      }),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipBtn(
                      label: '7d',
                      selected: _calendarRange == null &&
                          _rangeFilter == _RangeFilter.last7d,
                      onTap: () => setState(() {
                        _calendarRange = null;
                        _rangeFilter = _rangeFilter == _RangeFilter.last7d
                            ? _RangeFilter.all
                            : _RangeFilter.last7d;
                      }),
                    ),
                    if (_calendarRange != null) ...[
                      const SizedBox(width: 6),
                      InputChip(
                        avatar: Icon(
                          Symbols.calendar_month_rounded,
                          size: 14,
                          color: accent,
                        ),
                        label: Text(_formatCalendarRangeLabel(_calendarRange!)),
                        onPressed: _openCalendarPicker,
                        onDeleted: () => setState(() => _calendarRange = null),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ],
                    if (_hasActiveFilters) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: _resetFilters,
                        child: const Text('Reset'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),

              if (visible.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 24,
                    ),
                    child: Column(
                      children: [
                        Text(
                          'No matching activity events',
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: _resetFilters,
                          child: const Text('Clear filters'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          indent: 66,
                          endIndent: 16,
                          color: colorScheme.outlineVariant
                              .withValues(alpha: 0.35),
                        ),
                        itemBuilder: (context, index) {
                          final item = visible[index];
                          final isLockedAction =
                              item.action == LockStatus.locked;
                          final isYou = widget.currentUid == item.by &&
                              item.method == ActivityMethod.manual;
                          final timeLabel = item.createdAt != null
                              ? DateFormat.MMMd()
                                  .add_jm()
                                  .format(item.createdAt!)
                              : 'Just now';

                          final nodeBg = isLockedAction
                              ? (isDark
                                  ? SmartHomeColors.lockedDarkBg
                                  : SmartHomeColors.lockedLightBg)
                              : (isDark
                                  ? SmartHomeColors.unlockedDarkBg
                                  : SmartHomeColors.unlockedLightBg);
                          final nodeFg = isLockedAction
                              ? (isDark
                                  ? SmartHomeColors.lockedDarkFg
                                  : SmartHomeColors.lockedLightFg)
                              : (isDark
                                  ? SmartHomeColors.unlockedDarkFg
                                  : SmartHomeColors.unlockedLightFg);

                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: nodeBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    isLockedAction
                                        ? Symbols.lock_rounded
                                        : Symbols.lock_open_right_rounded,
                                    size: 19,
                                    fill: isLockedAction ? 1 : 0,
                                    color: nodeFg,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              isLockedAction
                                                  ? 'Padlock locked'
                                                  : 'Padlock unlocked',
                                              style: textTheme.titleSmall
                                                  ?.copyWith(fontSize: 13.5),
                                            ),
                                          ),
                                          Text(
                                            timeLabel,
                                            style: textTheme.bodySmall?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _MiniTag(
                                            icon: _methodIcon(item.method),
                                            label: item.method.label,
                                            fg: accent,
                                            bg: isDark
                                                ? SmartHomeColors
                                                    .lockedTileDarkBg
                                                : SmartHomeColors
                                                    .lockedTileLightBg,
                                          ),
                                          _MiniTag(
                                            label: item.source.label,
                                            fg: colorScheme.onSurfaceVariant,
                                            bg: isDark
                                                ? Colors.white
                                                    .withValues(alpha: 0.06)
                                                : SmartHomeColors
                                                    .lightSubtleSurface,
                                          ),
                                          if (isYou)
                                            _MiniTag(
                                              label: 'You',
                                              fg: colorScheme
                                                  .onPrimaryContainer,
                                              bg: colorScheme.primaryContainer,
                                            ),
                                        ],
                                      ),
                                      if (item.note != null &&
                                          item.note!.trim().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          item.note!,
                                          style: textTheme.bodySmall?.copyWith(
                                            fontSize: 11.5,
                                            color: colorScheme.onSurface,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 10,
                                        runSpacing: 2,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Symbols.person_rounded,
                                                size: 12.5,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                item.displayActor(
                                                  currentUid: widget.currentUid,
                                                ),
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontSize: 11,
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (item.batteryAtTime != null)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Symbols
                                                      .battery_std_rounded,
                                                  size: 12.5,
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 2),
                                                Text(
                                                  '${item.batteryAtTime}%',
                                                  style: textTheme.bodySmall
                                                      ?.copyWith(
                                                    fontSize: 11,
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          if (item.signalAtTime != null)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Symbols
                                                      .signal_cellular_alt_rounded,
                                                  size: 12.5,
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 2),
                                                Text(
                                                  '${item.signalAtTime} dBm',
                                                  style: textTheme.bodySmall
                                                      ?.copyWith(
                                                    fontSize: 11,
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      if (sorted.length > 10)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TextButton(
                            onPressed: () =>
                                setState(() => _showAll = !_showAll),
                            child: Text(
                              _showAll
                                  ? 'Show latest 10'
                                  : 'Show all ${sorted.length} events',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _StatMiniTile extends StatelessWidget {
  const _StatMiniTile({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? SmartHomeColors.darkCard : SmartHomeColors.lightSurface,
        borderRadius: BorderRadius.circular(12),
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
              fontSize: 10.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    this.icon,
    required this.label,
    required this.fg,
    required this.bg,
  });

  final IconData? icon;
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11.5, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
