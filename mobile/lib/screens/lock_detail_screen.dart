import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/activity_model.dart';
import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/battery_indicator.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';

class LockDetailScreen extends StatefulWidget {
  const LockDetailScreen({
    super.key,
    required this.lockId,
    this.initialLock,
    required this.authService,
    required this.lockService,
  });

  final String lockId;
  final SmartLock? initialLock;
  final AuthService authService;
  final LockService lockService;

  @override
  State<LockDetailScreen> createState() => _LockDetailScreenState();
}

class _LockDetailScreenState extends State<LockDetailScreen> {
  static const int _recentLimit = 10;

  late Stream<SmartLock?> _lockStream;
  late Stream<List<LockActivity>> _activitiesStream;
  bool _isToggling = false;
  bool _savingFeature = false;

  // Interactive mock IoT gimmick state
  double _simulatedDistanceMeters = 5.2;
  bool _ringingFinder = false;
  bool _scanningBiometric = false;
  bool _tappingNfc = false;

  @override
  void initState() {
    super.initState();
    _initStreams();
  }

  void _initStreams() {
    _lockStream = widget.lockService.watchLock(widget.lockId);
    _activitiesStream = widget.lockService.watchRecentActivities(
      widget.lockId,
      limit: _recentLimit,
    );
  }

  void _retry() {
    setState(_initStreams);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _handleToggle(
    SmartLock lock, {
    bool bypassDualAuth = false,
  }) async {
    final user = widget.authService.currentUser;
    if (user == null || _isToggling) return;

    // Dual-Auth Safety Shield gimmick for Titan Vault Industrial
    if (!bypassDualAuth &&
        lock.isLocked &&
        lock.supports(LockCapability.dualAuth) &&
        lock.features.dualAuthEnabled) {
      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Symbols.shield_lock_rounded,
                    color: Theme.of(ctx).colorScheme.primary,
                    fill: 1,
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Dual-Auth Safety Shield',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Confirm operator authorization to release "${lock.name}" (${lock.model.displayName}).',
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      icon: const Icon(Symbols.verified_user_rounded, size: 18),
                      label: const Text('Authorize Unlock'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _isToggling = true);
    try {
      await widget.lockService.toggleLockStatus(
        lockId: lock.id,
        currentStatus: lock.status,
        userId: user.uid,
      );
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) {
        setState(() => _isToggling = false);
      }
    }
  }

  Future<void> _updateFeature(
    SmartLock lock,
    LockFeatures nextFeatures, {
    String? guestPin,
    String? toastMessage,
  }) async {
    if (_savingFeature) return;
    setState(() => _savingFeature = true);
    try {
      await widget.lockService.updateLockFeatures(
        lockId: lock.id,
        features: nextFeatures,
        guestPin: guestPin,
      );
      if (toastMessage != null) _toast(toastMessage);
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _savingFeature = false);
    }
  }

  Future<void> _simulateBiometric(SmartLock lock) async {
    if (_scanningBiometric || _isToggling) return;
    setState(() => _scanningBiometric = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() => _scanningBiometric = false);
    _toast('Fingerprint matched (99.6%) — toggling padlock!');
    await _handleToggle(lock, bypassDualAuth: true);
  }

  Future<void> _simulateNfcTap(SmartLock lock) async {
    if (_tappingNfc || _isToggling) return;
    setState(() => _tappingNfc = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    setState(() => _tappingNfc = false);
    _toast('NFC encrypted token verified — toggling padlock!');
    await _handleToggle(lock, bypassDualAuth: true);
  }

  Future<void> _ringAcousticFinder(SmartLock lock) async {
    if (_ringingFinder) return;
    setState(() => _ringingFinder = true);
    _toast('Beeping "${lock.name}" at 85 dB over BLE 5.3...');
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _ringingFinder = false);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: IconButton.filledTonal(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Symbols.arrow_back_rounded, size: 20),
          ),
        ),
        title: Text(widget.initialLock?.name ?? 'Lock Control'),
      ),
      body: StreamBuilder<SmartLock?>(
        stream: _lockStream,
        initialData: widget.initialLock,
        builder: (context, lockSnapshot) {
          if (lockSnapshot.hasError) {
            final err = lockSnapshot.error!;
            return ErrorStateView(
              title: isLikelyNetworkError(err)
                  ? 'No internet connection'
                  : 'Failed to load lock',
              message: describeFirestoreError(err),
              isNetworkError: isLikelyNetworkError(err),
              onRetry: _retry,
            );
          }

          if (lockSnapshot.connectionState == ConnectionState.waiting &&
              !lockSnapshot.hasData) {
            return const LoadingStateView(message: 'Loading lock details...');
          }

          final lock = lockSnapshot.data;
          if (lock == null) {
            return const EmptyStateView(
              icon: Symbols.home_iot_device_rounded,
              title: 'Lock not found',
              subtitle: 'This smart padlock may have been removed.',
            );
          }

          final updatedFormatted = lock.updatedAt != null
              ? DateFormat.yMMMd().add_jm().format(lock.updatedAt!)
              : 'Just now';

          final heroRingBg = lock.isLocked
              ? (isDark
                  ? SmartHomeColors.lockedDarkBg
                  : SmartHomeColors.lockedLightBg)
              : (isDark
                  ? SmartHomeColors.unlockedDarkBg
                  : SmartHomeColors.unlockedLightBg);
          final heroAccent = lock.isLocked
              ? (isDark
                  ? SmartHomeColors.lockedDarkFg
                  : SmartHomeColors.lockedLightFg)
              : (isDark
                  ? SmartHomeColors.unlockedDarkFg
                  : SmartHomeColors.unlockedLightFg);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              // Flagship Smart Home Hero Interactive Control Dial
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      // Hardware Model + Protocol Header Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer
                              .withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Symbols.memory_rounded,
                              size: 14,
                              color: colorScheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${lock.model.displayName} · ${lock.model.protocol}',
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Interactive Circular Lock Dial
                      GestureDetector(
                        onTap: _isToggling ? null : () => _handleToggle(lock),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          width: 126,
                          height: 126,
                          decoration: BoxDecoration(
                            color: heroRingBg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: heroAccent.withValues(alpha: 0.35),
                              width: 5,
                            ),
                          ),
                          child: Center(
                            child: _isToggling
                                ? CircularProgressIndicator(
                                    strokeWidth: 3.2,
                                    strokeCap: StrokeCap.round,
                                    color: heroAccent,
                                  )
                                : AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 220),
                                    child: Icon(
                                      lock.isLocked
                                          ? Symbols.lock_rounded
                                          : Symbols.lock_open_right_rounded,
                                      key: ValueKey<LockStatus>(lock.status),
                                      size: 50,
                                      fill: lock.isLocked ? 1 : 0,
                                      color: heroAccent,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        lock.name,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      StatusBadge(status: lock.status, large: true),
                      const SizedBox(height: 10),
                      Text(
                        '${lock.room} · ${lock.serial} · Updated $updatedFormatted',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton.icon(
                          onPressed:
                              _isToggling ? null : () => _handleToggle(lock),
                          style: FilledButton.styleFrom(
                            backgroundColor: lock.isLocked
                                ? const Color(0xFFD97706)
                                : const Color(0xFF137333),
                            foregroundColor: Colors.white,
                          ),
                          icon: _isToggling
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    strokeCap: StrokeCap.round,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  lock.isLocked
                                      ? Symbols.lock_open_right_rounded
                                      : Symbols.lock_rounded,
                                  fill: lock.isLocked ? 0 : 1,
                                  size: 22,
                                ),
                          label: Text(
                            _isToggling
                                ? (lock.isLocked
                                    ? 'Unlocking Padlock...'
                                    : 'Locking Padlock...')
                                : (lock.isLocked
                                    ? 'Tap to Unlock'
                                    : 'Tap to Lock'),
                            style: const TextStyle(fontSize: 15.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Telemetry Row (Always includes Battery + Radio/FW Telemetry)
              Row(
                children: [
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Battery Health',
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 10),
                            BatteryIndicator(battery: lock.battery),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Radio & Firmware',
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  Symbols.signal_cellular_alt_rounded,
                                  size: 18,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${lock.signalStrength} dBm',
                                  style: textTheme.titleSmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${lock.firmware} · AES-256',
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (lock.isLowBattery) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? SmartHomeColors.dangerDarkBg
                        : SmartHomeColors.dangerLightBg,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Symbols.battery_alert_rounded,
                        fill: 1,
                        color: isDark
                            ? SmartHomeColors.dangerDarkFg
                            : SmartHomeColors.dangerLightFg,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Battery is below 20%. Replace the battery soon to keep remote control active.',
                          style: textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? SmartHomeColors.dangerDarkFg
                                : SmartHomeColors.dangerLightFg,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 22),

              // MODEL-ADAPTIVE SMART FEATURES SECTION
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Symbols.tune_rounded,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${lock.model.displayName} Features',
                          style: textTheme.titleMedium,
                        ),
                      ],
                    ),
                    Text(
                      lock.model.tier,
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // 1. Auto-Lock Timer (All models)
              if (lock.supports(LockCapability.autoLock)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Symbols.timer_rounded,
                                color: colorScheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Auto-Lock Timer',
                                      style: textTheme.titleSmall),
                                  Text(
                                    lock.features.autoLockEnabled
                                        ? 'Locks automatically ${lock.features.autoLockSeconds}s after unlock'
                                        : 'Manual locking only',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: lock.features.autoLockEnabled,
                              onChanged: _savingFeature
                                  ? null
                                  : (val) => _updateFeature(
                                        lock,
                                        lock.features
                                            .copyWith(autoLockEnabled: val),
                                        toastMessage:
                                            'Auto-Lock ${val ? 'enabled' : 'disabled'}.',
                                      ),
                            ),
                          ],
                        ),
                        if (lock.features.autoLockEnabled) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [15, 30, 60, 120].map((sec) {
                              final selected =
                                  lock.features.autoLockSeconds == sec;
                              return ChoiceChip(
                                showCheckmark: false,
                                selected: selected,
                                label: Text('${sec}s'),
                                onSelected: _savingFeature
                                    ? null
                                    : (_) => _updateFeature(
                                          lock,
                                          lock.features
                                              .copyWith(autoLockSeconds: sec),
                                          toastMessage:
                                              'Auto-Lock timer set to ${sec}s.',
                                        ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 2. Acoustic Finder (LockCore Mini)
              if (lock.supports(LockCapability.findBeep)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Symbols.volume_up_rounded,
                            color: colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Acoustic Padlock Finder',
                                  style: textTheme.titleSmall),
                              Text(
                                'Emit an 85 dB chime via BLE 5.3',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _ringingFinder
                              ? null
                              : () => _ringAcousticFinder(lock),
                          icon: Icon(
                            _ringingFinder
                                ? Symbols.graphic_eq_rounded
                                : Symbols.notifications_active_rounded,
                            size: 18,
                          ),
                          label: Text(_ringingFinder ? 'Beeping...' : 'Ring'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 3. UWB Hands-Free Proximity Auto-Unlock (Aegis Ultra UWB)
              if (lock.supports(LockCapability.uwbProximity)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Symbols.radar_rounded,
                                color: colorScheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('UWB Hands-Free Proximity',
                                      style: textTheme.titleSmall),
                                  Text(
                                    'Auto-unlocks within ${lock.features.proximityRangeMeters.toStringAsFixed(1)}m radius',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: lock.features.proximityUnlockEnabled,
                              onChanged: _savingFeature
                                  ? null
                                  : (val) => _updateFeature(
                                        lock,
                                        lock.features.copyWith(
                                          proximityUnlockEnabled: val,
                                        ),
                                        toastMessage:
                                            'UWB Hands-Free ${val ? 'armed' : 'paused'}.',
                                      ),
                            ),
                          ],
                        ),
                        if (lock.features.proximityUnlockEnabled) ...[
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Live Phone Distance Simulator',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                '${_simulatedDistanceMeters.toStringAsFixed(1)}m',
                                style: textTheme.titleSmall?.copyWith(
                                  color: _simulatedDistanceMeters <=
                                          lock.features.proximityRangeMeters
                                      ? (isDark
                                          ? SmartHomeColors.lockedDarkFg
                                          : SmartHomeColors.lockedLightFg)
                                      : colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            min: 0.5,
                            max: 8.0,
                            divisions: 15,
                            value: _simulatedDistanceMeters,
                            onChanged: (v) =>
                                setState(() => _simulatedDistanceMeters = v),
                            onChangeEnd: (v) async {
                              if (v <= lock.features.proximityRangeMeters &&
                                  lock.isLocked) {
                                _toast(
                                  'UWB detected phone at ${v.toStringAsFixed(1)}m — hands-free unlocking!',
                                );
                                await _handleToggle(lock, bypassDualAuth: true);
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 4. Biometric Touch / Face ID (Sentinel Pro Bio & Aegis Ultra UWB)
              if (lock.supports(LockCapability.biometric)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Symbols.fingerprint_rounded,
                                color: colorScheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Biometric Touch ID Sensor',
                                      style: textTheme.titleSmall),
                                  Text(
                                    '3D capacitive fingerprint · 0.3s unlock',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: lock.features.biometricEnabled,
                              onChanged: _savingFeature
                                  ? null
                                  : (val) => _updateFeature(
                                        lock,
                                        lock.features
                                            .copyWith(biometricEnabled: val),
                                      ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          onPressed: (!lock.features.biometricEnabled ||
                                  _scanningBiometric ||
                                  _isToggling)
                              ? null
                              : () => _simulateBiometric(lock),
                          icon: _scanningBiometric
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Symbols.fingerprint_rounded,
                                  size: 18),
                          label: Text(
                            _scanningBiometric
                                ? 'Verifying Biometric...'
                                : 'Simulate Touch ID Scan',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 5. Temporary Guest OTP PIN (Sentinel Pro Bio & Aegis Ultra UWB)
              if (lock.supports(LockCapability.guestPin)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Symbols.pin_rounded,
                                color: colorScheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('One-Time Guest PIN',
                                      style: textTheme.titleSmall),
                                  Text(
                                    'Temporary keypad access · valid 15 min',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            (lock.guestPin ?? '------')
                                .split('')
                                .join('  '),
                            textAlign: TextAlign.center,
                            style: textTheme.headlineSmall?.copyWith(
                              letterSpacing: 3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  if (lock.guestPin != null) {
                                    Clipboard.setData(
                                      ClipboardData(text: lock.guestPin!),
                                    );
                                    _toast(
                                      'Copied Guest PIN ${lock.guestPin}!',
                                    );
                                  }
                                },
                                icon: const Icon(Symbols.content_copy_rounded,
                                    size: 16),
                                label: const Text('Copy PIN'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _savingFeature
                                    ? null
                                    : () {
                                        final pin = generateGuestOtpPin();
                                        _updateFeature(
                                          lock,
                                          lock.features,
                                          guestPin: pin,
                                          toastMessage:
                                              'Rotated Guest PIN to $pin',
                                        );
                                      },
                                icon: const Icon(Symbols.refresh_rounded,
                                    size: 16),
                                label: const Text('Rotate PIN'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 6. NFC Tap / Industrial Keycard (Aegis Ultra UWB & Titan Vault)
              if (lock.supports(LockCapability.nfcTap)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Symbols.nfc_rounded,
                                color: colorScheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    lock.model == LockModelType.titanVault
                                        ? 'Industrial NFC Keycard'
                                        : 'NFC Tap-to-Unlock',
                                    style: textTheme.titleSmall,
                                  ),
                                  Text(
                                    'ISO 14443-A contactless key authentication',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: lock.features.nfcEnabled,
                              onChanged: _savingFeature
                                  ? null
                                  : (val) => _updateFeature(
                                        lock,
                                        lock.features.copyWith(nfcEnabled: val),
                                      ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          onPressed: (!lock.features.nfcEnabled ||
                                  _tappingNfc ||
                                  _isToggling)
                              ? null
                              : () => _simulateNfcTap(lock),
                          icon: _tappingNfc
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Symbols.contactless_rounded,
                                  size: 18),
                          label: Text(
                            _tappingNfc
                                ? 'Reading NFC Token...'
                                : 'Simulate NFC Tap',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 7. Dual-Auth Shield & GPS Telemetry (Titan Vault Industrial)
              if (lock.supports(LockCapability.dualAuth)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Symbols.shield_lock_rounded,
                                color: colorScheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Dual-Auth Safety Shield',
                                      style: textTheme.titleSmall),
                                  Text(
                                    'Requires extra authorization sheet before unlocking',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: lock.features.dualAuthEnabled,
                              onChanged: _savingFeature
                                  ? null
                                  : (val) => _updateFeature(
                                        lock,
                                        lock.features
                                            .copyWith(dualAuthEnabled: val),
                                        toastMessage:
                                            'Dual-Auth Shield ${val ? 'armed' : 'disabled'}.',
                                      ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              Symbols.location_on_rounded,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'GPS Geo-Tag: -6.2088° S, 106.8456° E · LoRaWAN OK',
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 8. Tamper / Seismic Siren
              if (lock.supports(LockCapability.tamperAlarm)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Symbols.crisis_alert_rounded,
                              color: isDark
                                  ? SmartHomeColors.dangerDarkFg
                                  : SmartHomeColors.dangerLightFg,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    lock.model == LockModelType.titanVault
                                        ? 'Seismic Anti-Cut Siren (110 dB)'
                                        : 'Tamper & Vibration Alarm',
                                    style: textTheme.titleSmall,
                                  ),
                                  Text(
                                    'Instant alarm alert on forced entry attempt',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: lock.features.tamperAlarmEnabled,
                              onChanged: _savingFeature
                                  ? null
                                  : (val) => _updateFeature(
                                        lock,
                                        lock.features
                                            .copyWith(tamperAlarmEnabled: val),
                                        toastMessage:
                                            'Tamper siren ${val ? 'armed' : 'disarmed'}.',
                                      ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: !lock.features.tamperAlarmEnabled
                              ? null
                              : () => _toast(
                                    'Alarm drill triggered on "${lock.name}" — 110 dB acoustic check passed!',
                                  ),
                          icon: const Icon(Symbols.notifications_active_rounded,
                              size: 16),
                          label: const Text('Run Siren Drill'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              const SizedBox(height: 10),

              // Recent Activity Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Symbols.history_rounded,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text('Recent Activity', style: textTheme.titleMedium),
                      ],
                    ),
                    Text(
                      'Latest $_recentLimit',
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Recent Activity Stream
              StreamBuilder<List<LockActivity>>(
                stream: _activitiesStream,
                builder: (context, actSnapshot) {
                  if (actSnapshot.hasError) {
                    final err = actSnapshot.error!;
                    return Card(
                      child: ErrorStateView(
                        title: 'Could not load activity',
                        message: describeFirestoreError(err),
                        isNetworkError: isLikelyNetworkError(err),
                        onRetry: _retry,
                      ),
                    );
                  }

                  if (actSnapshot.connectionState == ConnectionState.waiting &&
                      !actSnapshot.hasData) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: LoadingStateView(
                          message: 'Loading recent activity...',
                        ),
                      ),
                    );
                  }

                  final activities = actSnapshot.data ?? <LockActivity>[];
                  if (activities.isEmpty) {
                    return const Card(
                      child: EmptyStateView(
                        icon: Symbols.history_rounded,
                        title: 'No activity yet',
                        subtitle:
                            'Lock or unlock this padlock to record its first event.',
                      ),
                    );
                  }

                  final currentUid = widget.authService.currentUser?.uid;

                  return Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: activities.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        indent: 68,
                        endIndent: 16,
                        color:
                            colorScheme.outlineVariant.withValues(alpha: 0.4),
                      ),
                      itemBuilder: (context, index) {
                        final item = activities[index];
                        final isLockedAction = item.action == LockStatus.locked;
                        final isYou = currentUid == item.by;
                        final timeLabel = item.createdAt != null
                            ? DateFormat.MMMd().add_jm().format(item.createdAt!)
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

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: nodeBg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              isLockedAction
                                  ? Symbols.lock_rounded
                                  : Symbols.lock_open_right_rounded,
                              size: 20,
                              fill: isLockedAction ? 1 : 0,
                              color: nodeFg,
                            ),
                          ),
                          title: Text(
                            isLockedAction
                                ? 'Padlock locked'
                                : 'Padlock unlocked',
                            style: textTheme.titleSmall?.copyWith(fontSize: 14),
                          ),
                          subtitle: Row(
                            children: [
                              if (isYou)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'You',
                                    style: textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      color: colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  item.by,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          trailing: Text(
                            timeLabel,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 11.5,
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
