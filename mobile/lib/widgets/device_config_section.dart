import 'dart:async';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';

class DeviceConfigSection extends StatefulWidget {
  const DeviceConfigSection({
    super.key,
    required this.lock,
    required this.lockService,
    required this.onDeleted,
  });

  final SmartLock lock;
  final LockService lockService;
  final VoidCallback onDeleted;

  @override
  State<DeviceConfigSection> createState() => _DeviceConfigSectionState();
}

class _DeviceConfigSectionState extends State<DeviceConfigSection> {
  bool _runningDiag = false;
  bool _charging = false;
  int _chargingLevel = 0;
  int _lastSyncedBattery = 0;
  Timer? _chargingTimer;
  _DiagSnapshot? _diag;

  @override
  void initState() {
    super.initState();
    _chargingLevel = widget.lock.battery;
    _lastSyncedBattery = widget.lock.battery;
  }

  @override
  void didUpdateWidget(covariant DeviceConfigSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_charging && widget.lock.battery != oldWidget.lock.battery) {
      _chargingLevel = widget.lock.battery;
      _lastSyncedBattery = widget.lock.battery;
    }
  }

  @override
  void dispose() {
    _chargingTimer?.cancel();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 2), content: Text(msg)),
    );
  }

  Future<void> _runDiagnostics() async {
    if (_runningDiag) return;
    setState(() => _runningDiag = true);
    await Future<void>.delayed(const Duration(milliseconds: 850));
    if (!mounted) return;

    final lock = widget.lock;
    final voltage = (3.2 + (lock.battery / 100.0) * 1.0).toStringAsFixed(2);
    final rssiQuality = describeSignalQuality(lock.signalStrength);

    setState(() {
      _runningDiag = false;
      _diag = _DiagSnapshot(
        solenoid: 'Nominal · 18ms',
        voltage: '${voltage}V (${lock.battery}%)',
        radio: '${lock.signalStrength} dBm ($rssiQuality)',
        crypto: 'AES-256-GCM OK',
      );
    });
    _toast('Hardware self-test passed on "${lock.name}"');
  }

  Future<void> _toggleCharging() async {
    final lock = widget.lock;
    if (_charging) {
      _chargingTimer?.cancel();
      _chargingTimer = null;
      final finalLevel = _chargingLevel;
      setState(() => _charging = false);
      try {
        if (finalLevel != _lastSyncedBattery) {
          await widget.lockService.updateLockConfig(
            lockId: lock.id,
            battery: finalLevel,
          );
          _lastSyncedBattery = finalLevel;
        }
        _toast('Charging paused at $finalLevel% · synced');
      } catch (e) {
        _toast(describeFirestoreError(e));
      }
      return;
    }

    if (lock.battery >= 100) return;

    setState(() {
      _charging = true;
      _chargingLevel = lock.battery;
      _lastSyncedBattery = lock.battery;
    });

    _chargingTimer = Timer.periodic(const Duration(milliseconds: 280), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final prev = _chargingLevel;
      final next = (prev + 2).clamp(0, 100);
      setState(() => _chargingLevel = next);

      final crossedLow = prev < 20 && next >= 20;
      final hitCheckpoint = next - _lastSyncedBattery >= 10;
      final reachedFull = next >= 100;

      if (crossedLow || hitCheckpoint || reachedFull) {
        _lastSyncedBattery = next;
        unawaited(
          widget.lockService
              .updateLockConfig(lockId: lock.id, battery: next)
              .catchError((_) {}),
        );
      }

      if (reachedFull) {
        timer.cancel();
        _chargingTimer = null;
        setState(() => _charging = false);
        _toast('Battery fully charged (100%) · synced');
      }
    });
  }

  Future<void> _confirmUnpair() async {
    final lock = widget.lock;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unpair padlock?'),
        content: Text(
          'This removes "${lock.name}" (${lock.serial}) from your fleet and syncs across web and mobile.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            child: const Text('Unpair'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await widget.lockService.deleteLock(lock.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unpaired "${lock.name}"')),
        );
        widget.onDeleted();
      }
    } catch (e) {
      _toast(describeFirestoreError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = widget.lock;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;
    final accent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;
    final dangerFg =
        isDark ? SmartHomeColors.dangerDarkFg : SmartHomeColors.dangerLightFg;

    final hasUpdate = lock.hasFirmwareUpdate;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Icon(Symbols.settings_rounded, size: 19, color: accent),
              const SizedBox(width: 8),
              Text('Device & Firmware', style: textTheme.titleMedium),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              // 1. Rename & Zone
              ListTile(
                onTap: () => showRenameZoneSheet(
                  context: context,
                  lock: lock,
                  lockService: widget.lockService,
                ),
                leading: _RowIconBox(
                  icon: Symbols.edit_rounded,
                  color: accent,
                ),
                title: Text(
                  'Name & site zone',
                  style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                ),
                subtitle: Text(
                  '${lock.name} · ${lock.zone}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
                trailing: Icon(
                  Symbols.chevron_right_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Divider(height: 1, indent: 56, endIndent: 16, color: borderColor),

              // 2. OTA Firmware Update
              ListTile(
                onTap: () => showFirmwareOtaSheet(
                  context: context,
                  lock: lock,
                  lockService: widget.lockService,
                ),
                leading: _RowIconBox(
                  icon: Symbols.system_update_alt_rounded,
                  color: hasUpdate
                      ? accent
                      : (isDark
                          ? SmartHomeColors.lockedDarkFg
                          : SmartHomeColors.lockedLightFg),
                ),
                title: Text(
                  'Firmware update',
                  style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                ),
                subtitle: Text(
                  hasUpdate
                      ? '${lock.firmware} → ${lock.model.latestFirmware} available'
                      : '${lock.firmware} · Up to date',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasUpdate)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Update',
                          style: textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    const SizedBox(width: 4),
                    Icon(
                      Symbols.chevron_right_rounded,
                      size: 20,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, indent: 56, endIndent: 16, color: borderColor),

              // 3. Hardware Self-Test
              ListTile(
                onTap: _runningDiag ? null : _runDiagnostics,
                leading: _RowIconBox(
                  icon: Symbols.monitor_heart_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  'Hardware self-test',
                  style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                ),
                subtitle: Text(
                  _runningDiag
                      ? 'Checking solenoid, voltage & radio...'
                      : (_diag != null
                          ? 'Passed · ${_diag!.voltage} · ${_diag!.radio}'
                          : 'Test shackle actuator, battery & AES-256 chip'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
                trailing: _runningDiag
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        'Run',
                        style: textTheme.labelMedium?.copyWith(
                          color: accent,
                          fontSize: 12,
                        ),
                      ),
              ),

              if (_diag != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? SmartHomeColors.darkCanvas
                          : SmartHomeColors.lightSubtleSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        _DiagPill(label: 'Solenoid', value: _diag!.solenoid),
                        _DiagPill(label: 'Cell', value: _diag!.voltage),
                        _DiagPill(label: 'Radio', value: _diag!.radio),
                        _DiagPill(label: 'Crypto', value: _diag!.crypto),
                      ],
                    ),
                  ),
                ),

              Divider(height: 1, indent: 56, endIndent: 16, color: borderColor),

              // 4. Smooth Simulated Battery Charging
              ListTile(
                onTap: (!_charging && lock.battery >= 100)
                    ? null
                    : _toggleCharging,
                leading: _RowIconBox(
                  icon: Symbols.battery_charging_full_rounded,
                  color: _charging
                      ? (isDark
                          ? SmartHomeColors.unlockedDarkFg
                          : SmartHomeColors.unlockedLightFg)
                      : (isDark
                          ? SmartHomeColors.lockedDarkFg
                          : SmartHomeColors.lockedLightFg),
                ),
                title: Text(
                  _charging
                      ? 'Charging padlock ($_chargingLevel%)'
                      : 'Simulate battery charging',
                  style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                ),
                subtitle: Text(
                  _charging
                      ? 'USB-C / Solar trickle active · tap Stop to pause'
                      : (lock.battery >= 100
                          ? 'Battery already at 100%'
                          : 'Smoothly charge from ${lock.battery}% upward'),
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
                trailing: Text(
                  _charging
                      ? 'Stop'
                      : (lock.battery >= 100 ? 'Full' : 'Charge'),
                  style: textTheme.labelMedium?.copyWith(
                    color: _charging
                        ? (isDark
                            ? SmartHomeColors.unlockedDarkFg
                            : SmartHomeColors.unlockedLightFg)
                        : (lock.battery >= 100
                            ? colorScheme.onSurfaceVariant
                            : (isDark
                                ? SmartHomeColors.lockedDarkFg
                                : SmartHomeColors.lockedLightFg)),
                    fontSize: 12,
                  ),
                ),
              ),
              if (_charging)
                Padding(
                  padding: const EdgeInsets.fromLTRB(56, 0, 16, 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: _chargingLevel / 100.0,
                      minHeight: 6,
                      color: isDark
                          ? SmartHomeColors.lockedDarkFg
                          : SmartHomeColors.lockedLightFg,
                    ),
                  ),
                ),
              Divider(height: 1, indent: 56, endIndent: 16, color: borderColor),

              // 5. Simulate Offline / Reconnect
              ListTile(
                onTap: _charging
                    ? null
                    : () async {
                        final nextOnline = !lock.online;
                        try {
                          await widget.lockService.updateLockConfig(
                            lockId: lock.id,
                            online: nextOnline,
                          );
                          _toast(
                            nextOnline
                                ? '"${lock.name}" is back online'
                                : '"${lock.name}" set offline · visible in Alerts',
                          );
                        } catch (e) {
                          _toast(describeFirestoreError(e));
                        }
                      },
                leading: _RowIconBox(
                  icon: lock.online
                      ? Symbols.wifi_off_rounded
                      : Symbols.wifi_rounded,
                  color: lock.online
                      ? (isDark
                          ? SmartHomeColors.unlockedDarkFg
                          : SmartHomeColors.unlockedLightFg)
                      : accent,
                ),
                title: Text(
                  lock.online ? 'Simulate offline' : 'Reconnect padlock',
                  style: textTheme.titleSmall?.copyWith(fontSize: 13.5),
                ),
                subtitle: Text(
                  lock.online
                      ? 'Test offline padlock alert & remote lock guard'
                      : 'Currently offline — tap to restore gateway link',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
                trailing: Text(
                  lock.online ? 'Disconnect' : 'Reconnect',
                  style: textTheme.labelMedium?.copyWith(
                    color: lock.online
                        ? (isDark
                            ? SmartHomeColors.unlockedDarkFg
                            : SmartHomeColors.unlockedLightFg)
                        : accent,
                    fontSize: 12,
                  ),
                ),
              ),
              Divider(height: 1, indent: 56, endIndent: 16, color: borderColor),

              // 6. Unpair Padlock
              ListTile(
                onTap: _charging ? null : _confirmUnpair,
                leading: _RowIconBox(
                  icon: Symbols.delete_outline_rounded,
                  color: dangerFg,
                ),
                title: Text(
                  'Unpair padlock',
                  style: textTheme.titleSmall?.copyWith(
                    fontSize: 13.5,
                    color: dangerFg,
                  ),
                ),
                subtitle: Text(
                  'Remove ${lock.serial} from your account',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> showRenameZoneSheet({
  required BuildContext context,
  required SmartLock lock,
  required LockService lockService,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _RenameZoneSheet(lock: lock, lockService: lockService),
  );
}

Future<void> showFirmwareOtaSheet({
  required BuildContext context,
  required SmartLock lock,
  required LockService lockService,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _FirmwareOtaSheet(lock: lock, lockService: lockService),
  );
}

class _RenameZoneSheet extends StatefulWidget {
  const _RenameZoneSheet({
    required this.lock,
    required this.lockService,
  });

  final SmartLock lock;
  final LockService lockService;

  @override
  State<_RenameZoneSheet> createState() => _RenameZoneSheetState();
}

class _RenameZoneSheetState extends State<_RenameZoneSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _zoneController;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.lock.name);
    _zoneController = TextEditingController(text: widget.lock.zone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _zoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final nextName = _nameController.text.trim();
      final nextZone = _zoneController.text.trim().isEmpty
          ? 'Warehouse'
          : _zoneController.text.trim();
      await widget.lockService.updateLockConfig(
        lockId: widget.lock.id,
        name: nextName,
        zone: nextZone,
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated "$nextName" ($nextZone)')),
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
            Text('Padlock Settings', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${widget.lock.model.displayName} · ${widget.lock.serial}',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Padlock name',
                hintText: 'e.g., Warehouse Main Gate',
                counterText: '',
              ),
              validator: (val) {
                final v = val?.trim() ?? '';
                if (v.isEmpty) return 'Padlock name is required.';
                if (v.length > 100) return 'Maximum 100 characters.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _zoneController,
              maxLength: 40,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Site zone',
                hintText: 'e.g., Loading Dock',
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: kSiteZonePresets.map((preset) {
                final active =
                    _zoneController.text.trim().toLowerCase() ==
                        preset.toLowerCase();
                return InkWell(
                  onTap: _saving
                      ? null
                      : () => setState(() => _zoneController.text = preset),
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
                      preset,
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
              const SizedBox(height: 12),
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
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save changes'),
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

class _FirmwareOtaSheet extends StatefulWidget {
  const _FirmwareOtaSheet({
    required this.lock,
    required this.lockService,
  });

  final SmartLock lock;
  final LockService lockService;

  @override
  State<_FirmwareOtaSheet> createState() => _FirmwareOtaSheetState();
}

class _FirmwareOtaSheetState extends State<_FirmwareOtaSheet> {
  static const List<({double progress, String label})> _stages = [
    (progress: 0.22, label: 'Verifying hardware signature & SHA-256 manifest...'),
    (progress: 0.56, label: 'Transferring encrypted firmware over radio...'),
    (progress: 0.84, label: 'Flashing secure padlock bootloader...'),
    (progress: 1.0, label: 'Validating checksum & rebooting MCU...'),
  ];

  bool _checking = false;
  bool _flashing = false;
  bool _completed = false;
  double _progress = 0;
  String _stageLabel = '';
  String? _statusMessage;
  String? _error;

  late String _currentFirmware;

  @override
  void initState() {
    super.initState();
    _currentFirmware = widget.lock.firmware;
  }

  bool get _hasUpdate => isFirmwareUpdateAvailable(
        _currentFirmware,
        widget.lock.model.latestFirmware,
      );

  Future<void> _checkUpdates() async {
    if (_checking || _flashing) return;
    setState(() {
      _checking = true;
      _statusMessage = null;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() {
      _checking = false;
      _statusMessage = _hasUpdate
          ? 'Signed OTA package ${widget.lock.model.latestFirmware} ready to install.'
          : 'Your padlock is already on the latest firmware ($_currentFirmware).';
    });
  }

  Future<void> _installUpdate() async {
    if (_flashing || !_hasUpdate || widget.lock.isLowBattery) return;
    setState(() {
      _flashing = true;
      _error = null;
      _statusMessage = null;
      _progress = 0.08;
      _stageLabel = 'Starting encrypted OTA session...';
    });

    try {
      for (final stage in _stages) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (!mounted) return;
        setState(() {
          _progress = stage.progress;
          _stageLabel = stage.label;
        });
      }

      final targetFw = widget.lock.model.latestFirmware;
      await widget.lockService.updateLockConfig(
        lockId: widget.lock.id,
        firmware: targetFw,
      );
      if (!mounted) return;

      setState(() {
        _flashing = false;
        _completed = true;
        _currentFirmware = targetFw;
        _stageLabel = 'Updated to $targetFw and synced across devices.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _flashing = false;
        _error = describeFirestoreError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = widget.lock;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;
    final accent =
        isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;
    final lockedFg =
        isDark ? SmartHomeColors.lockedDarkFg : SmartHomeColors.lockedLightFg;
    final dangerFg =
        isDark ? SmartHomeColors.dangerDarkFg : SmartHomeColors.dangerLightFg;
    final dangerBg =
        isDark ? SmartHomeColors.dangerDarkBg : SmartHomeColors.dangerLightBg;

    return PopScope(
      canPop: !_flashing,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Symbols.system_update_alt_rounded, color: accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('OTA Firmware Update', style: textTheme.titleLarge),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _hasUpdate
                        ? accent.withValues(alpha: 0.14)
                        : lockedFg.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _hasUpdate ? 'Update Ready' : 'Up to Date',
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _hasUpdate ? accent : lockedFg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${lock.name} · ${lock.model.displayName} (${lock.model.protocol})',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),

            // Version box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? SmartHomeColors.darkCanvas
                    : SmartHomeColors.lightSubtleSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Current: $_currentFirmware',
                        style: textTheme.labelMedium,
                      ),
                      Text(
                        'Latest: ${lock.model.latestFirmware} (${lock.model.firmwareSizeKb} KB)',
                        style: textTheme.labelMedium?.copyWith(color: accent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lock.model.firmwareChangelog,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            if (_hasUpdate && (lock.isLowBattery || lock.isOffline) && !_flashing) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: dangerBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      lock.isOffline
                          ? Symbols.wifi_off_rounded
                          : Symbols.battery_alert_rounded,
                      size: 18,
                      color: dangerFg,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        lock.isOffline
                            ? 'Padlock is offline. Reconnect before installing OTA updates.'
                            : 'Battery must be at least 20% to install OTA updates (currently ${lock.battery}%).',
                        style: textTheme.bodySmall?.copyWith(
                          color: dangerFg,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_flashing || _completed) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 7,
                  color: _completed ? lockedFg : accent,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _stageLabel,
                      style: textTheme.bodySmall?.copyWith(
                        color: _completed
                            ? lockedFg
                            : colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  Text(
                    '${(_progress * 100).round()}%',
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: _completed ? lockedFg : accent,
                    ),
                  ),
                ],
              ),
            ],

            if (_statusMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusMessage!,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],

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
                    onPressed: _flashing
                        ? null
                        : (_completed
                            ? () => Navigator.of(context).pop()
                            : _checkUpdates),
                    child: _checking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_completed ? 'Done' : 'Check again'),
                  ),
                ),
                if (!_completed) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: (!_hasUpdate ||
                              lock.isLowBattery ||
                              lock.isOffline ||
                              _flashing)
                          ? null
                          : _installUpdate,
                      child: Text(
                        _flashing
                            ? 'Flashing...'
                            : (_hasUpdate
                                ? 'Install ${lock.model.latestFirmware}'
                                : 'Up to date'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RowIconBox extends StatelessWidget {
  const _RowIconBox({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

class _DiagSnapshot {
  const _DiagSnapshot({
    required this.solenoid,
    required this.voltage,
    required this.radio,
    required this.crypto,
  });

  final String solenoid;
  final String voltage;
  final String radio;
  final String crypto;
}

class _DiagPill extends StatelessWidget {
  const _DiagPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            fontSize: 10,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
