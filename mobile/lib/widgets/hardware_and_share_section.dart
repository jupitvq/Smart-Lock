import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';

class HardwareAndShareSection extends StatefulWidget {
  const HardwareAndShareSection({
    super.key,
    required this.lock,
    required this.lockService,
  });

  final SmartLock lock;
  final LockService lockService;

  @override
  State<HardwareAndShareSection> createState() =>
      _HardwareAndShareSectionState();
}

class _HardwareAndShareSectionState extends State<HardwareAndShareSection> {
  String? _revokingId;

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 2), content: Text(msg)),
    );
  }

  Future<void> _revoke(SharedAccessEntry entry) async {
    if (_revokingId != null) return;
    setState(() => _revokingId = entry.id);
    try {
      final next = widget.lock.sharedUsers
          .where((u) => u.id != entry.id)
          .toList();
      await widget.lockService.updateLockConfig(
        lockId: widget.lock.id,
        sharedUsers: next,
      );
      _toast('Revoked access for ${entry.name}');
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _revokingId = null);
    }
  }

  Future<void> _openShareSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _ShareAccessSheet(
        lock: widget.lock,
        lockService: widget.lockService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lock = widget.lock;
    final components = getHardwareComponents(lock);
    final healthyCount = components
        .where((c) => c.level == ComponentHealthLevel.healthy)
        .length;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;
    final accent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. HARDWARE COMPONENT HEALTH
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Symbols.memory_rounded, size: 19, color: accent),
                  const SizedBox(width: 8),
                  Text('Hardware Health', style: textTheme.titleMedium),
                ],
              ),
              Text(
                '$healthyCount/${components.length} healthy',
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 11.5,
                  color: healthyCount == components.length
                      ? (isDark
                          ? SmartHomeColors.lockedDarkFg
                          : SmartHomeColors.lockedLightFg)
                      : (isDark
                          ? SmartHomeColors.unlockedDarkFg
                          : SmartHomeColors.unlockedLightFg),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: components.map((comp) {
                final Color statusFg = switch (comp.level) {
                  ComponentHealthLevel.critical => isDark
                      ? SmartHomeColors.dangerDarkFg
                      : SmartHomeColors.dangerLightFg,
                  ComponentHealthLevel.warning => isDark
                      ? SmartHomeColors.unlockedDarkFg
                      : SmartHomeColors.unlockedLightFg,
                  ComponentHealthLevel.healthy => isDark
                      ? SmartHomeColors.lockedDarkFg
                      : SmartHomeColors.lockedLightFg,
                };
                final Color statusBg = switch (comp.level) {
                  ComponentHealthLevel.critical => isDark
                      ? SmartHomeColors.dangerDarkBg
                      : SmartHomeColors.dangerLightBg,
                  ComponentHealthLevel.warning => isDark
                      ? SmartHomeColors.unlockedDarkBg
                      : SmartHomeColors.unlockedLightBg,
                  ComponentHealthLevel.healthy => isDark
                      ? SmartHomeColors.lockedDarkBg
                      : SmartHomeColors.lockedLightBg,
                };

                return SizedBox(
                  width: tileWidth,
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: isDark
                          ? SmartHomeColors.darkCard
                          : SmartHomeColors.lightSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: comp.level == ComponentHealthLevel.critical
                            ? statusFg.withValues(alpha: 0.5)
                            : borderColor,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                comp.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: statusBg,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                comp.statusLabel,
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: statusFg,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          comp.metric,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 10.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 18),

        // 2. SHARED ACCESS
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Symbols.group_rounded, size: 19, color: accent),
                  const SizedBox(width: 8),
                  Text('Shared Access', style: textTheme.titleMedium),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Copy invite info',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text:
                              'Smart Padlock Invite — ${lock.name} (${lock.serial}) · ${lock.model.displayName}',
                        ),
                      );
                      _toast('Copied invite summary');
                    },
                    icon: const Icon(Symbols.content_copy_rounded, size: 17),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _openShareSheet,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    icon: const Icon(Symbols.person_add_rounded, size: 16),
                    label: const Text('Share', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: lock.sharedUsers.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Symbols.lock_person_rounded,
                        size: 20,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Only you currently have access. Tap Share to invite a teammate or courier.',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (int i = 0; i < lock.sharedUsers.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: 56,
                          endIndent: 16,
                          color: borderColor,
                        ),
                      _SharedUserTile(
                        entry: lock.sharedUsers[i],
                        revoking: _revokingId == lock.sharedUsers[i].id,
                        onRevoke: () => _revoke(lock.sharedUsers[i]),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _SharedUserTile extends StatelessWidget {
  const _SharedUserTile({
    required this.entry,
    required this.revoking,
    required this.onRevoke,
  });

  final SharedAccessEntry entry;
  final bool revoking;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final accent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;

    final initials = (entry.name.trim().isNotEmpty
            ? entry.name.trim()
            : entry.email)
        .substring(0, 1)
        .toUpperCase();

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: CircleAvatar(
        radius: 17,
        backgroundColor: accent.withValues(alpha: 0.14),
        foregroundColor: accent,
        child: Text(
          initials,
          style: textTheme.labelMedium?.copyWith(
            color: accent,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall?.copyWith(fontSize: 13),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              entry.roleLabel,
              style: textTheme.labelSmall?.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
        ],
      ),
      subtitle: Text(
        '${entry.email} · ${entry.expiresLabel}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodySmall?.copyWith(
          fontSize: 11,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: revoking
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : IconButton(
              tooltip: 'Revoke access',
              onPressed: onRevoke,
              icon: Icon(
                Symbols.close_rounded,
                size: 18,
                color: colorScheme.error,
              ),
            ),
    );
  }
}

class _ShareAccessSheet extends StatefulWidget {
  const _ShareAccessSheet({
    required this.lock,
    required this.lockService,
  });

  final SmartLock lock;
  final LockService lockService;

  @override
  State<_ShareAccessSheet> createState() => _ShareAccessSheetState();
}

class _ShareAccessSheetState extends State<_ShareAccessSheet> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  String _role = 'operator';
  String _expiresLabel = '7 days';
  bool _saving = false;
  String? _error;

  static const _roles = <(String id, String label)>[
    ('operator', 'Operator'),
    ('guest', 'Guest'),
    ('admin', 'Admin'),
  ];
  static const _durations = <String>[
    '24 hours',
    '7 days',
    '30 days',
    'Permanent',
  ];

  @override
  void dispose() {
    _emailCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _saving) return;
    final email = _emailCtrl.text.trim().toLowerCase();
    if (widget.lock.sharedUsers
        .any((u) => u.email.toLowerCase() == email)) {
      setState(() => _error = 'This email already has access.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final derivedName = _nameCtrl.text.trim().isNotEmpty
          ? _nameCtrl.text.trim()
          : email.split('@').first;
      final entry = SharedAccessEntry(
        id: 'share-${DateTime.now().millisecondsSinceEpoch}',
        name: derivedName,
        email: email,
        role: _role,
        expiresLabel: _expiresLabel,
        grantedAt: DateTime.now().toIso8601String(),
      );
      await widget.lockService.updateLockConfig(
        lockId: widget.lock.id,
        sharedUsers: [...widget.lock.sharedUsers, entry],
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Shared access with $derivedName ($_expiresLabel)')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = describeFirestoreError(e);
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Share Padlock Access', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${widget.lock.name} · ${widget.lock.serial}',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Recipient email',
                hintText: 'teammate@company.com',
              ),
              validator: (v) {
                final trimmed = v?.trim() ?? '';
                if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(trimmed)) {
                  return 'Enter a valid email address.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Name (optional)',
                hintText: 'e.g., Alex Technician',
              ),
            ),
            const SizedBox(height: 12),
            Text('Role', style: textTheme.labelSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: _roles.map((r) {
                final selected = _role == r.$1;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  label: Text(r.$2),
                  onSelected: _saving
                      ? null
                      : (_) => setState(() => _role = r.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Text('Access duration', style: textTheme.labelSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _durations.map((dur) {
                final active = _expiresLabel == dur;
                return InkWell(
                  onTap: _saving
                      ? null
                      : () => setState(() => _expiresLabel = dur),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: active ? accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: active ? Colors.transparent : borderColor,
                      ),
                    ),
                    child: Text(
                      dur,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 11.5,
                        color: active
                            ? (isDark ? const Color(0xFF0F1117) : Colors.white)
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: textTheme.bodySmall?.copyWith(color: colorScheme.error),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Grant access'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
