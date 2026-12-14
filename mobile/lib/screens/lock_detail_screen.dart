import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/activity_model.dart';
import '../models/lock_model.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import '../widgets/device_config_section.dart';
import '../widgets/hardware_and_share_section.dart';
import '../widgets/state_views.dart';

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

  // Cooldown state
  DateTime? _actuatorCooldownUntil;
  Timer? _cooldownTimer;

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

  static const int _cooldownDurationSec = 4;

  int get _actuatorCooldownSeconds {
    final end = _actuatorCooldownUntil;
    if (end == null) return 0;
    final ms = end.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  double get _actuatorCooldownProgress {
    final end = _actuatorCooldownUntil;
    if (end == null) return 0;
    final ms = end.difference(DateTime.now()).inMilliseconds;
    if (ms <= 0) return 0;
    return (ms / (_cooldownDurationSec * 1000)).clamp(0.0, 1.0);
  }

  void _startActuatorCooldown([int seconds = _cooldownDurationSec]) {
    _actuatorCooldownUntil = DateTime.now().add(Duration(seconds: seconds));
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_actuatorCooldownSeconds <= 0) {
        _actuatorCooldownUntil = null;
        t.cancel();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _handleToggle(
    SmartLock lock, {
    bool bypassDualAuth = false,
    String? sourceLabel,
  }) async {
    final user = widget.authService.currentUser;
    if (user == null || _isToggling) return;
    if (lock.isOffline) {
      _toast('${lock.name} is offline — reconnect first');
      return;
    }
    if (_actuatorCooldownSeconds > 0) {
      _toast('Motor cooling down (${_actuatorCooldownSeconds}s)...');
      return;
    }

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
                'Authorize vault release for "${lock.name}" (${lock.model.displayName}).',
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
                      label: const Text('Authorize'),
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
      final next = await widget.lockService.toggleLockStatus(
        lockId: lock.id,
        currentStatus: lock.status,
        userId: user.uid,
      );
      _startActuatorCooldown(_cooldownDurationSec);
      _toast(
        sourceLabel != null
            ? '$sourceLabel — ${lock.name} ${next.value}'
            : '${lock.name} ${next.value}',
      );
    } catch (e) {
      _toast(describeFirestoreError(e));
    } finally {
      if (mounted) setState(() => _isToggling = false);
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
    await _handleToggle(
      lock,
      bypassDualAuth: true,
      sourceLabel: 'Touch ID verified (99.6%)',
    );
  }

  Future<void> _simulateNfcTap(SmartLock lock) async {
    if (_tappingNfc || _isToggling) return;
    setState(() => _tappingNfc = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    setState(() => _tappingNfc = false);
    await _handleToggle(
      lock,
      bypassDualAuth: true,
      sourceLabel: 'NFC keycard verified',
    );
  }

  Future<void> _ringAcousticFinder(SmartLock lock) async {
    if (_ringingFinder) return;
    setState(() => _ringingFinder = true);
    _toast('Beeping "${lock.name}" at 85 dB over BLE 5.3...');
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _ringingFinder = false);
  }

  List<_QuickModeAction> _buildQuickModes(SmartLock lock) {
    final modes = <_QuickModeAction>[
      _QuickModeAction(
        label: 'Auto-Lock',
        icon: Symbols.timer_rounded,
        active: lock.features.autoLockEnabled,
        onTap: () => _updateFeature(
          lock,
          lock.features.copyWith(autoLockEnabled: !lock.features.autoLockEnabled),
          toastMessage:
              'Auto-Lock ${!lock.features.autoLockEnabled ? 'enabled' : 'disabled'}',
        ),
      ),
    ];

    if (lock.supports(LockCapability.uwbProximity)) {
      modes.add(
        _QuickModeAction(
          label: 'UWB',
          icon: Symbols.radar_rounded,
          active: lock.features.proximityUnlockEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(
              proximityUnlockEnabled: !lock.features.proximityUnlockEnabled,
            ),
            toastMessage:
                'UWB Proximity ${!lock.features.proximityUnlockEnabled ? 'armed' : 'paused'}',
          ),
        ),
      );
    }
    if (lock.supports(LockCapability.dropSensor)) {
      modes.add(
        _QuickModeAction(
          label: 'Shock',
          icon: Symbols.local_shipping_rounded,
          active: lock.features.dropSensorEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(
              dropSensorEnabled: !lock.features.dropSensorEnabled,
            ),
            toastMessage:
                'Impact sensor ${!lock.features.dropSensorEnabled ? 'armed' : 'paused'}',
          ),
        ),
      );
    }
    if (lock.supports(LockCapability.solarCharge)) {
      modes.add(
        _QuickModeAction(
          label: 'Solar',
          icon: Symbols.solar_power_rounded,
          active: lock.features.solarBoostEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(
              solarBoostEnabled: !lock.features.solarBoostEnabled,
            ),
            toastMessage:
                'Solar Boost ${!lock.features.solarBoostEnabled ? 'enabled' : 'standard'}',
          ),
        ),
      );
    }
    if (lock.supports(LockCapability.biometric)) {
      modes.add(
        _QuickModeAction(
          label: 'Touch ID',
          icon: Symbols.fingerprint_rounded,
          active: lock.features.biometricEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(
              biometricEnabled: !lock.features.biometricEnabled,
            ),
            toastMessage:
                'Touch ID ${!lock.features.biometricEnabled ? 'enabled' : 'disabled'}',
          ),
        ),
      );
    }
    if (lock.supports(LockCapability.dualAuth)) {
      modes.add(
        _QuickModeAction(
          label: 'Dual-Auth',
          icon: Symbols.shield_lock_rounded,
          active: lock.features.dualAuthEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(
              dualAuthEnabled: !lock.features.dualAuthEnabled,
            ),
            toastMessage:
                'Dual-Auth Shield ${!lock.features.dualAuthEnabled ? 'armed' : 'disabled'}',
          ),
        ),
      );
    }
    if (lock.supports(LockCapability.nfcTap)) {
      modes.add(
        _QuickModeAction(
          label: 'NFC',
          icon: Symbols.nfc_rounded,
          active: lock.features.nfcEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(nfcEnabled: !lock.features.nfcEnabled),
            toastMessage:
                'NFC ${!lock.features.nfcEnabled ? 'enabled' : 'disabled'}',
          ),
        ),
      );
    }
    if (lock.supports(LockCapability.tamperAlarm)) {
      modes.add(
        _QuickModeAction(
          label: 'Siren',
          icon: Symbols.crisis_alert_rounded,
          active: lock.features.tamperAlarmEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(
              tamperAlarmEnabled: !lock.features.tamperAlarmEnabled,
            ),
            toastMessage:
                'Tamper Siren ${!lock.features.tamperAlarmEnabled ? 'armed' : 'disarmed'}',
          ),
        ),
      );
    }
    if (lock.supports(LockCapability.findBeep)) {
      modes.add(
        _QuickModeAction(
          label: 'Finder',
          icon: Symbols.volume_up_rounded,
          active: _ringingFinder,
          onTap: () => _ringAcousticFinder(lock),
        ),
      );
    }

    return modes.take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;

    return StreamBuilder<SmartLock?>(
      stream: _lockStream,
      initialData: widget.initialLock,
      builder: (context, lockSnapshot) {
        final activeLock = lockSnapshot.data ?? widget.initialLock;

        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 60,
            centerTitle: false,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: borderColor),
            ),
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Symbols.arrow_back_rounded, size: 22),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  activeLock?.name ?? 'Smart Padlock',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(fontSize: 15.5),
                ),
                if (activeLock != null)
                  Text(
                    '${activeLock.model.displayName} · ${activeLock.zone}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            actions: [
              if (activeLock != null)
                IconButton(
                  tooltip: 'Rename & settings',
                  onPressed: () => showRenameZoneSheet(
                    context: context,
                    lock: activeLock,
                    lockService: widget.lockService,
                  ),
                  icon: const Icon(Symbols.edit_rounded, size: 19),
                ),
              const SizedBox(width: 6),
            ],
          ),
          body: Builder(
            builder: (context) {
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
                return const LoadingStateView(
                  message: 'Syncing smart padlock...',
                );
              }

              final lock = lockSnapshot.data;
              if (lock == null) {
                return const EmptyStateView(
                  icon: Symbols.lock_rounded,
                  title: 'Padlock not found',
                  subtitle: 'This smart padlock may have been removed.',
                );
              }

          final quickModes = _buildQuickModes(lock);
          final cd = _actuatorCooldownSeconds;
          final dialAccent = lock.isLowBattery
              ? (isDark
                  ? SmartHomeColors.dangerDarkFg
                  : SmartHomeColors.dangerLightFg)
              : lock.isLocked
                  ? (isDark
                      ? SmartHomeColors.darkLavender
                      : SmartHomeColors.seedLight)
                  : (isDark
                      ? SmartHomeColors.unlockedDarkFg
                      : SmartHomeColors.unlockedLightFg);

          final rightStatValue = lock.supports(LockCapability.solarCharge)
              ? '+4.2W'
              : lock.supports(LockCapability.dropSensor)
                  ? 'Shock OK'
                  : lock.supports(LockCapability.uwbProximity)
                      ? '${lock.features.proximityRangeMeters.toStringAsFixed(1)}m'
                      : lock.firmware;
          final rightStatLabel = lock.supports(LockCapability.solarCharge)
              ? 'Solar'
              : lock.supports(LockCapability.dropSensor)
                  ? '3-Axis'
                  : lock.supports(LockCapability.uwbProximity)
                      ? 'UWB Range'
                      : 'Firmware';

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              if (lock.isOffline) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? SmartHomeColors.dangerDarkBg
                        : SmartHomeColors.dangerLightBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark
                              ? SmartHomeColors.dangerDarkFg
                              : SmartHomeColors.dangerLightFg)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Symbols.wifi_off_rounded,
                        size: 19,
                        color: isDark
                            ? SmartHomeColors.dangerDarkFg
                            : SmartHomeColors.dangerLightFg,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Padlock is offline. Remote toggling & OTA are paused.',
                          style: textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? SmartHomeColors.dangerDarkFg
                                : SmartHomeColors.dangerLightFg,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await widget.lockService.updateLockConfig(
                            lockId: lock.id,
                            online: true,
                          );
                          _toast('${lock.name} reconnected');
                        },
                        child: const Text('Reconnect'),
                      ),
                    ],
                  ),
                ),
              ],

              if (lock.failedAttempts > 0) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? SmartHomeColors.unlockedDarkBg
                        : SmartHomeColors.unlockedLightBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark
                              ? SmartHomeColors.unlockedDarkFg
                              : SmartHomeColors.unlockedLightFg)
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Symbols.pin_rounded,
                        size: 19,
                        color: isDark
                            ? SmartHomeColors.unlockedDarkFg
                            : SmartHomeColors.unlockedLightFg,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${lock.failedAttempts} wrong PIN ${lock.failedAttempts == 1 ? 'attempt' : 'attempts'} detected.',
                          style: textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? SmartHomeColors.unlockedDarkFg
                                : SmartHomeColors.unlockedLightFg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await widget.lockService.updateLockConfig(
                            lockId: lock.id,
                            failedAttempts: 0,
                          );
                          _toast('Cleared wrong PIN alert');
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                ),
              ],

              if (lock.tamperAlert) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? SmartHomeColors.dangerDarkBg
                        : SmartHomeColors.dangerLightBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark
                              ? SmartHomeColors.dangerDarkFg
                              : SmartHomeColors.dangerLightFg)
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Symbols.crisis_alert_rounded,
                        size: 19,
                        color: isDark
                            ? SmartHomeColors.dangerDarkFg
                            : SmartHomeColors.dangerLightFg,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          lock.tamperReason?.isNotEmpty == true
                              ? 'Tamper: ${lock.tamperReason}'
                              : 'Tamper shock sensor triggered.',
                          style: textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? SmartHomeColors.dangerDarkFg
                                : SmartHomeColors.dangerLightFg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await widget.lockService.updateLockConfig(
                            lockId: lock.id,
                            tamperAlert: false,
                            tamperReason: '',
                          );
                          _toast('Dismissed tamper alert');
                        },
                        child: const Text('Dismiss'),
                      ),
                    ],
                  ),
                ),
              ],

              // 1. TOP QUICK-MODE CONTROLS
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: quickModes.map((m) {
                  final activeBg = isDark
                      ? SmartHomeColors.seedDark
                      : SmartHomeColors.seedLight;
                  final activeFg =
                      isDark ? const Color(0xFF0F1117) : Colors.white;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        onTap: _savingFeature ? null : m.onTap,
                        borderRadius: BorderRadius.circular(14),
                        child: Column(
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              height: 44,
                              decoration: BoxDecoration(
                                color: m.active
                                    ? activeBg
                                    : (isDark
                                        ? SmartHomeColors.darkCard
                                        : SmartHomeColors.lightSurface),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: m.active
                                      ? Colors.transparent
                                      : borderColor,
                                ),
                              ),
                              child: Center(
                                child: Icon(
                                  m.icon,
                                  size: 20,
                                  fill: m.active ? 1 : 0,
                                  color: m.active
                                      ? activeFg
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              m.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                fontWeight: m.active
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: m.active
                                    ? colorScheme.onSurface
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // 2. HERO RADIAL TICK-MARK DIAL CARD
              Container(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                decoration: BoxDecoration(
                  color: isDark
                      ? SmartHomeColors.darkCard
                      : SmartHomeColors.lightSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    // Radial Tick Dial + Inner Sphere
                    SizedBox(
                      width: 236,
                      height: 224,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: const Size(228, 228),
                            painter: _SmartLockTickDialPainter(
                              progress: lock.battery / 100.0,
                              activeColor: dialAccent,
                              inactiveColor: isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : const Color(0xFFE2E8F0),
                              tipColor: isDark
                                  ? SmartHomeColors.darkLime
                                  : dialAccent,
                            ),
                          ),
                          // Clean Inner Dial Surface
                          Container(
                            width: 142,
                            height: 142,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? SmartHomeColors.darkCanvas
                                  : SmartHomeColors.lightSurface,
                              shape: BoxShape.circle,
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  lock.isLocked
                                      ? Symbols.lock_rounded
                                      : Symbols.lock_open_right_rounded,
                                  size: 24,
                                  fill: lock.isLocked ? 1 : 0,
                                  color: dialAccent,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${lock.battery}%',
                                  style: textTheme.headlineMedium?.copyWith(
                                    fontSize: 32,
                                    color: lock.isLowBattery
                                        ? (isDark
                                            ? SmartHomeColors.dangerDarkFg
                                            : SmartHomeColors.dangerLightFg)
                                        : colorScheme.onSurface,
                                  ),
                                ),
                                Text(
                                  lock.isLocked ? 'Locked' : 'Unlocked',
                                  style: textTheme.labelMedium?.copyWith(
                                    fontSize: 12,
                                    color: dialAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Auto-Lock Timer Stepper Pills at Bottom of Arc (Ref #1!)
                          Positioned(
                            bottom: 0,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '15s',
                                  style: textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                _DialStepButton(
                                  icon: Symbols.remove_rounded,
                                  onTap: _savingFeature ||
                                          lock.features.autoLockSeconds <= 15
                                      ? null
                                      : () {
                                          final nextSec = (lock
                                                      .features.autoLockSeconds -
                                                  15)
                                              .clamp(15, 120);
                                          _updateFeature(
                                            lock,
                                            lock.features.copyWith(
                                              autoLockEnabled: true,
                                              autoLockSeconds: nextSec,
                                            ),
                                            toastMessage:
                                                'Auto-Lock set to ${nextSec}s',
                                          );
                                        },
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    lock.features.autoLockEnabled
                                        ? '${lock.features.autoLockSeconds}s'
                                        : 'Off',
                                    style: textTheme.labelMedium?.copyWith(
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                _DialStepButton(
                                  icon: Symbols.add_rounded,
                                  onTap: _savingFeature ||
                                          lock.features.autoLockSeconds >= 120
                                      ? null
                                      : () {
                                          final nextSec = (lock
                                                      .features.autoLockSeconds +
                                                  15)
                                              .clamp(15, 120);
                                          _updateFeature(
                                            lock,
                                            lock.features.copyWith(
                                              autoLockEnabled: true,
                                              autoLockSeconds: nextSec,
                                            ),
                                            toastMessage:
                                                'Auto-Lock set to ${nextSec}s',
                                          );
                                        },
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '120s',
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
                    ),
                    const SizedBox(height: 22),

                    // 3. LEFT STAT — CENTER GLOWING LOCK ORB — RIGHT STAT (Ref #1!)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Column(
                          children: [
                            Text(
                              '${lock.signalStrength} dBm',
                              style: textTheme.titleMedium?.copyWith(
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              'Signal · ${describeSignalQuality(lock.signalStrength)}',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                color: lock.signalStrength >= -50
                                    ? (isDark
                                        ? SmartHomeColors.lockedDarkFg
                                        : SmartHomeColors.lockedLightFg)
                                    : lock.signalStrength >= -65
                                        ? (isDark
                                            ? SmartHomeColors.seedDark
                                            : SmartHomeColors.seedLight)
                                        : lock.signalStrength >= -75
                                            ? (isDark
                                                ? SmartHomeColors.unlockedDarkFg
                                                : SmartHomeColors
                                                    .unlockedLightFg)
                                            : (isDark
                                                ? SmartHomeColors.dangerDarkFg
                                                : SmartHomeColors
                                                    .dangerLightFg),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        // Clean Circular Lock / Unlock Action Button
                        Material(
                          color: Colors.transparent,
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: (_isToggling || cd > 0)
                                ? null
                                : () => _handleToggle(lock),
                            customBorder: const CircleBorder(),
                            child: SizedBox(
                              width: 66,
                              height: 66,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: 62,
                                    height: 62,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: cd > 0
                                          ? (isDark
                                              ? SmartHomeColors.darkCanvas
                                              : SmartHomeColors
                                                  .lightSubtleSurface)
                                          : lock.isLocked
                                              ? (isDark
                                                  ? SmartHomeColors
                                                      .unlockedDarkFg
                                                  : const Color(0xFFD97706))
                                              : (isDark
                                                  ? SmartHomeColors.seedDark
                                                  : SmartHomeColors.seedLight),
                                      border: cd > 0
                                          ? Border.all(color: borderColor)
                                          : null,
                                    ),
                                    child: Center(
                                      child: _isToggling
                                          ? SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.4,
                                                color: isDark
                                                    ? const Color(0xFF0F1117)
                                                    : Colors.white,
                                              ),
                                            )
                                          : cd > 0
                                              ? Text(
                                                  '${cd}s',
                                                  style: textTheme.titleMedium
                                                      ?.copyWith(
                                                    fontSize: 16,
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                    fontFeatures: const [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                )
                                              : Icon(
                                                  lock.isLocked
                                                      ? Symbols
                                                          .lock_open_right_rounded
                                                      : Symbols.lock_rounded,
                                                  size: 26,
                                                  fill: lock.isLocked ? 0 : 1,
                                                  color: isDark
                                                      ? const Color(0xFF0F1117)
                                                      : Colors.white,
                                                ),
                                    ),
                                  ),
                                  if (cd > 0)
                                    SizedBox(
                                      width: 62,
                                      height: 62,
                                      child: CircularProgressIndicator(
                                        value: _actuatorCooldownProgress,
                                        strokeWidth: 2.5,
                                        color: isDark
                                            ? SmartHomeColors.seedDark
                                            : SmartHomeColors.seedLight,
                                        backgroundColor: Colors.transparent,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Column(
                          children: [
                            Text(
                              rightStatValue,
                              style: textTheme.titleMedium?.copyWith(
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              rightStatLabel,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      cd > 0
                          ? 'Please wait before toggling again'
                          : (lock.isLocked
                              ? 'Tap to unlock · ${lock.serial}'
                              : 'Tap to lock · ${lock.serial}'),
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

              if (lock.isLowBattery) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(15),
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
                          'Battery is below 20% (${lock.battery}%). Recharge or swap battery soon.',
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

              const SizedBox(height: 18),

              // 4. MODEL-SPECIFIC SMART PADLOCK HARDWARE CARDS
              // CargoLock Fleet Pro: Impact / Drop Sensor + GPS Logistics Card
              if (lock.supports(LockCapability.dropSensor)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: isDark
                                ? SmartHomeColors.unlockedDarkBg
                                : SmartHomeColors.unlockedLightBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            Symbols.local_shipping_rounded,
                            fill: 1,
                            color: isDark
                                ? SmartHomeColors.unlockedDarkFg
                                : SmartHomeColors.unlockedLightFg,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Cargo Shock & Drop Sensor',
                                  style: textTheme.titleSmall),
                              Text(
                                lock.features.dropSensorEnabled
                                    ? '3-axis accelerometer armed · Shackle intact'
                                    : 'Impact telemetry paused',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Helios Solar Padlock: Solar Trickle Strip Card
              if (lock.supports(LockCapability.solarCharge)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: isDark
                                ? SmartHomeColors.lockedDarkBg
                                : SmartHomeColors.lockedLightBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            Symbols.solar_power_rounded,
                            fill: 1,
                            color: isDark
                                ? SmartHomeColors.lockedDarkFg
                                : SmartHomeColors.lockedLightFg,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Solar Trickle Charging',
                                  style: textTheme.titleSmall),
                              Text(
                                '+4.2W Outdoor Strip · IP68 Padlock Seal OK',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Aegis Ultra UWB: Live Proximity Distance Slider
              if (lock.supports(LockCapability.uwbProximity)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Symbols.radar_rounded,
                                    color: dialAccent, size: 20),
                                const SizedBox(width: 8),
                                Text('UWB Proximity Radar',
                                    style: textTheme.titleSmall),
                              ],
                            ),
                            Text(
                              '${_simulatedDistanceMeters.toStringAsFixed(1)}m',
                              style: textTheme.titleSmall?.copyWith(
                                color: dialAccent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Drag below ${lock.features.proximityRangeMeters.toStringAsFixed(1)}m to simulate hands-free auto-unlock',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                        Slider(
                          min: 0.5,
                          max: 8.0,
                          divisions: 15,
                          value: _simulatedDistanceMeters,
                          onChanged: lock.features.proximityUnlockEnabled
                              ? (v) =>
                                  setState(() => _simulatedDistanceMeters = v)
                              : null,
                          onChangeEnd: (v) async {
                            if (v <= lock.features.proximityRangeMeters &&
                                lock.isLocked) {
                              await _handleToggle(
                                lock,
                                bypassDualAuth: true,
                                sourceLabel:
                                    'UWB detected phone at ${v.toStringAsFixed(1)}m',
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Biometric Touch ID + NFC Quick Actions Row
              if (lock.supports(LockCapability.biometric) ||
                  lock.supports(LockCapability.nfcTap)) ...[
                Row(
                  children: [
                    if (lock.supports(LockCapability.biometric))
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: (!lock.features.biometricEnabled ||
                                  _scanningBiometric ||
                                  cd > 0)
                              ? null
                              : () => _simulateBiometric(lock),
                          icon: const Icon(Symbols.fingerprint_rounded,
                              size: 18),
                          label: Text(
                            _scanningBiometric ? 'Scanning' : 'Touch ID',
                          ),
                        ),
                      ),
                    if (lock.supports(LockCapability.biometric) &&
                        lock.supports(LockCapability.nfcTap))
                      const SizedBox(width: 10),
                    if (lock.supports(LockCapability.nfcTap))
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: (!lock.features.nfcEnabled ||
                                  _tappingNfc ||
                                  cd > 0)
                              ? null
                              : () => _simulateNfcTap(lock),
                          icon: const Icon(Symbols.contactless_rounded,
                              size: 18),
                          label: Text(
                            _tappingNfc ? 'Reading' : 'NFC Tap',
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],

              // One-Time Guest OTP PIN Card
              if (lock.supports(LockCapability.guestPin)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Symbols.pin_rounded,
                                    color: dialAccent, size: 20),
                                const SizedBox(width: 8),
                                Text('One-Time Guest PIN',
                                    style: textTheme.titleSmall),
                              ],
                            ),
                            Text(
                              'Valid 15m',
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            (lock.guestPin ?? '------').split('').join('  '),
                            textAlign: TextAlign.center,
                            style: textTheme.headlineSmall?.copyWith(
                              letterSpacing: 3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  if (lock.guestPin != null) {
                                    Clipboard.setData(
                                      ClipboardData(text: lock.guestPin!),
                                    );
                                    _toast('Copied Guest PIN ${lock.guestPin}');
                                  }
                                },
                                icon: const Icon(Symbols.content_copy_rounded,
                                    size: 16),
                                label: const Text('Copy'),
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
                                label: const Text('Rotate'),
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

              // Titan Vault GPS + Siren Drill or Mini Acoustic Finder
              if (lock.supports(LockCapability.geoTelemetry)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Symbols.location_on_rounded, color: dialAccent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Industrial GPS Geo-Tag',
                                  style: textTheme.titleSmall),
                              Text(
                                '-6.2088° S, 106.8456° E · LoRaWAN OK',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: !lock.features.tamperAlarmEnabled
                              ? null
                              : () => _toast(
                                    '110 dB seismic siren check passed on "${lock.name}"!',
                                  ),
                          child: const Text('Siren Drill'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              const SizedBox(height: 14),

              // 5. HARDWARE COMPONENT HEALTH & SHARED ACCESS
              HardwareAndShareSection(
                lock: lock,
                lockService: widget.lockService,
              ),

              const SizedBox(height: 18),

              // 6. DEVICE CONFIGURATION, OTA FIRMWARE & MAINTENANCE
              DeviceConfigSection(
                lock: lock,
                lockService: widget.lockService,
                onDeleted: () {
                  if (mounted) Navigator.of(context).pop();
                },
              ),

              const SizedBox(height: 18),

              // 6. RECENT ACTIVITY TIMELINE (Latest 10)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Symbols.history_rounded,
                            size: 20, color: dialAccent),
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
                            'Tap the lock button above to lock or unlock this padlock.',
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
                            colorScheme.outlineVariant.withValues(alpha: 0.35),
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
      },
    );
  }
}

class _QuickModeAction {
  const _QuickModeAction({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
}

class _DialStepButton extends StatelessWidget {
  const _DialStepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: isDark
              ? SmartHomeColors.darkCanvas
              : SmartHomeColors.lightSubtleSurface,
          shape: BoxShape.circle,
          border: Border.all(
            color: isDark
                ? SmartHomeColors.darkBorder
                : SmartHomeColors.lightBorder,
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: onTap == null
              ? Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.4)
              : Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

/// Custom radial tick-mark arc gauge inspired by flagship IoT Smart Home dials.
class _SmartLockTickDialPainter extends CustomPainter {
  const _SmartLockTickDialPainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    required this.tipColor,
  });

  final double progress;
  final Color activeColor;
  final Color inactiveColor;
  final Color tipColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2 - 6;
    final innerRadius = outerRadius - 14;
    const totalTicks = 44;
    const startAngle = 150 * math.pi / 180; // bottom-left
    const sweepAngle = 240 * math.pi / 180; // spans top to bottom-right

    final clamped = progress.clamp(0.0, 1.0);
    final activeTicks = (totalTicks * clamped).round();

    for (int i = 0; i <= totalTicks; i++) {
      final frac = i / totalTicks;
      final angle = startAngle + sweepAngle * frac;
      final isLit = i <= activeTicks;

      final p1 = Offset(
        center.dx + innerRadius * math.cos(angle),
        center.dy + innerRadius * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + outerRadius * math.cos(angle),
        center.dy + outerRadius * math.sin(angle),
      );

      final paint = Paint()
        ..color = isLit ? activeColor : inactiveColor
        ..strokeWidth = isLit ? 2.6 : 2.0
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(p1, p2, paint);
    }

    // Glowing indicator dot at current value angle
    final tipAngle = startAngle + sweepAngle * clamped;
    final tipRadius = outerRadius + 2;
    final tipOffset = Offset(
      center.dx + tipRadius * math.cos(tipAngle),
      center.dy + tipRadius * math.sin(tipAngle),
    );
    canvas.drawCircle(
      tipOffset,
      6.5,
      Paint()..color = tipColor.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      tipOffset,
      4.2,
      Paint()..color = tipColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SmartLockTickDialPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.inactiveColor != inactiveColor ||
        oldDelegate.tipColor != tipColor;
  }
}
