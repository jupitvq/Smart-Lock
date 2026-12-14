import 'dart:async';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';

class AutoPairScreen extends StatefulWidget {
  const AutoPairScreen({
    super.key,
    required this.lockService,
    required this.onPairedSuccess,
  });

  final LockService lockService;
  final VoidCallback onPairedSuccess;

  @override
  State<AutoPairScreen> createState() => _AutoPairScreenState();
}

class _AutoPairScreenState extends State<AutoPairScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _radarController;
  List<DiscoveredIotDevice> _discovered = <DiscoveredIotDevice>[];
  bool _scanning = true;
  Timer? _scanTimer;

  @override
  void initState() {
    super.initState();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _startScan();
  }

  void _startScan() {
    _scanTimer?.cancel();
    setState(() {
      _scanning = true;
      _discovered = <DiscoveredIotDevice>[];
    });
    _scanTimer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _discovered = discoverNearbyMockLocks();
      });
    });
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _radarController.dispose();
    super.dispose();
  }

  Future<void> _openPairingSheet(DiscoveredIotDevice device) async {
    final paired = await showModalBottomSheet<bool>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _PairingHandshakeSheet(
        device: device,
        lockService: widget.lockService,
      ),
    );

    if (paired == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Paired ${device.factoryName} (${device.serial})',
          ),
        ),
      );
      widget.onPairedSuccess();
    }
  }

  Future<void> _openManualModelSheet() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _ManualModelAddSheet(lockService: widget.lockService),
    );

    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Smart lock registered & synced!')),
      );
      widget.onPairedSuccess();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Animated Radar Hero Card
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
            child: Column(
              children: [
                SizedBox(
                  height: 152,
                  width: 152,
                  child: AnimatedBuilder(
                    animation: _radarController,
                    builder: (context, child) {
                      final t = _radarController.value;
                      final t2 = (t + 0.5) % 1.0;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          _RadarRing(progress: t, color: colorScheme.primary),
                          _RadarRing(progress: t2, color: colorScheme.primary),
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Symbols.bluetooth_searching_rounded,
                              size: 32,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _scanning
                      ? 'Searching for New Padlocks...'
                      : '${_discovered.length} New Padlocks Ready to Pair',
                  style: textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Unpaired factory padlocks broadcasting BLE 5.3, Matter, UWB & LoRaWAN beacons',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _scanning ? null : _startScan,
                      icon: const Icon(Symbols.refresh_rounded, size: 18),
                      label: Text(_scanning ? 'Scanning...' : 'Rescan Radar'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openManualModelSheet,
                      icon: const Icon(Symbols.add_rounded, size: 18),
                      label: const Text('Add by Model'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Factory-New Padlocks Nearby',
            style: textTheme.titleSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),

        if (_scanning)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          ..._discovered.map(
            (device) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer
                                  .withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              Symbols.sensors_rounded,
                              color: colorScheme.onPrimaryContainer,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        device.model.displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleMedium?.copyWith(
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (Theme.of(context).brightness ==
                                                    Brightness.dark
                                                ? SmartHomeColors.lockedDarkBg
                                                : SmartHomeColors.lockedLightBg),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'New',
                                        style: textTheme.labelSmall?.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? SmartHomeColors.lockedDarkFg
                                              : SmartHomeColors.lockedLightFg,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${device.model.tier} · ${device.model.protocol} · ${device.model.firmware}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w500,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton(
                            onPressed: () => _openPairingSheet(device),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                            child: const Text('Pair'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Symbols.signal_cellular_alt_rounded,
                            size: 16,
                            color: device.rssi >= -50
                                ? (Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? SmartHomeColors.lockedDarkFg
                                    : SmartHomeColors.lockedLightFg)
                                : device.rssi >= -65
                                    ? (Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? SmartHomeColors.seedDark
                                        : SmartHomeColors.seedLight)
                                    : device.rssi >= -75
                                        ? (Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? SmartHomeColors.unlockedDarkFg
                                            : SmartHomeColors.unlockedLightFg)
                                        : (Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? SmartHomeColors.dangerDarkFg
                                            : SmartHomeColors.dangerLightFg),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${device.rssi} dBm (${describeSignalQuality(device.rssi)}) · ${device.distanceLabel}',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${device.serial} · ${device.battery}%',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: device.model.featureLabels
                            .map(
                              (feat) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  feat,
                                  style: textTheme.labelSmall?.copyWith(
                                    fontSize: 10.5,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RadarRing extends StatelessWidget {
  const _RadarRing({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final size = 64 + (88 * progress);
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.45;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: opacity),
          width: 2,
        ),
        color: color.withValues(alpha: opacity * 0.25),
      ),
    );
  }
}

class _PairingHandshakeSheet extends StatefulWidget {
  const _PairingHandshakeSheet({
    required this.device,
    required this.lockService,
  });

  final DiscoveredIotDevice device;
  final LockService lockService;

  @override
  State<_PairingHandshakeSheet> createState() => _PairingHandshakeSheetState();
}

class _PairingHandshakeSheetState extends State<_PairingHandshakeSheet> {
  static const List<String> _steps = [
    'Connecting via encrypted BLE / Matter channel...',
    'Exchanging AES-256-GCM hardware keys...',
    'Provisioning model capabilities & cloud sync...',
  ];

  int _step = 0;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _runHandshake();
  }

  Future<void> _runHandshake() async {
    try {
      await Future<void>.delayed(const Duration(milliseconds: 550));
      if (!mounted) return;
      setState(() => _step = 1);

      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      setState(() => _step = 2);

      await widget.lockService.createLock(
        name: widget.device.factoryName,
        serial: widget.device.serial,
        battery: widget.device.battery,
        model: widget.device.model,
        zone: 'Unassigned',
        signalStrength: widget.device.rssi,
      );

      if (!mounted) return;
      setState(() => _done = true);

      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = describeFirestoreError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: _error != null
                  ? colorScheme.errorContainer
                  : _done
                      ? (isDark
                          ? SmartHomeColors.lockedDarkBg
                          : SmartHomeColors.lockedLightBg)
                      : colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: _error != null
                  ? Icon(Symbols.error_rounded,
                      color: colorScheme.error, size: 32)
                  : _done
                      ? Icon(
                          Symbols.check_circle_rounded,
                          fill: 1,
                          size: 36,
                          color: isDark
                              ? SmartHomeColors.lockedDarkFg
                              : SmartHomeColors.lockedLightFg,
                        )
                      : const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            strokeCap: StrokeCap.round,
                          ),
                        ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            _error != null
                ? 'Pairing Failed'
                : _done
                    ? 'Padlock Paired!'
                    : 'Pairing ${widget.device.factoryName}',
            style: textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            _error ??
                (_done
                    ? 'Paired with factory defaults. Rename or set a site zone anytime in Device Settings.'
                    : _steps[_step]),
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          if (_error == null)
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: _done ? 1.0 : (_step + 1) * 0.3,
                minHeight: 7,
              ),
            )
          else
            FilledButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Close'),
            ),
        ],
      ),
    );
  }
}

class _ManualModelAddSheet extends StatefulWidget {
  const _ManualModelAddSheet({required this.lockService});

  final LockService lockService;

  @override
  State<_ManualModelAddSheet> createState() => _ManualModelAddSheetState();
}

class _ManualModelAddSheetState extends State<_ManualModelAddSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController(
    text: LockModelType.uwbShackle.displayName,
  );
  final _serialCtrl = TextEditingController(text: generateValidSerial());
  final _batteryCtrl = TextEditingController(text: '100');
  LockModelType _model = LockModelType.uwbShackle;
  bool _nameTouched = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _serialCtrl.dispose();
    _batteryCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.lockService.createLock(
        name: _nameCtrl.text,
        serial: _serialCtrl.text,
        battery: int.parse(_batteryCtrl.text.trim()),
        model: _model,
        zone: 'Unassigned',
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = describeFirestoreError(e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Register Smart Padlock by Model', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Choose padlock hardware model to configure its smart features.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: LockModelType.values.map((m) {
                final selected = _model == m;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  label: Text('${m.displayName} (${m.tier})'),
                  onSelected: _saving
                      ? null
                      : (_) => setState(() {
                            _model = m;
                            if (!_nameTouched) {
                              _nameCtrl.text = m.displayName;
                            }
                          }),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_model.displayName} · ${_model.protocol}',
                    style: textTheme.labelMedium?.copyWith(
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _model.featureLabels.join(' · '),
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_error != null) ...[
              Text(
                _error!,
                style: textTheme.bodySmall?.copyWith(color: colorScheme.error),
              ),
              const SizedBox(height: 10),
            ],
            TextFormField(
              controller: _nameCtrl,
              onChanged: (_) => _nameTouched = true,
              decoration: InputDecoration(
                labelText: 'Device Name',
                hintText: _model.displayName,
                helperText: 'Defaults to factory product name (rename anytime in Settings)',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Device name is required.'
                  : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _serialCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Serial (LK + 6 digits)',
                    ),
                    validator: (v) {
                      final trimmed = v?.trim() ?? '';
                      if (!RegExp(r'^LK[0-9]{6}$').hasMatch(trimmed)) {
                        return 'Use LK + 6 digits';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 112,
                  child: TextFormField(
                    controller: _batteryCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Battery %'),
                    validator: (v) {
                      final n = int.tryParse(v?.trim() ?? '');
                      if (n == null || n < 0 || n > 100) return '0–100';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Pair & Register Lock'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
