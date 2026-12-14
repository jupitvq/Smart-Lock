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
  bool _intercomActive = false;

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

  int get _actuatorCooldownSeconds {
    final end = _actuatorCooldownUntil;
    if (end == null) return 0;
    final ms = end.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  void _startActuatorCooldown([int seconds = 4]) {
    _actuatorCooldownUntil = DateTime.now().add(Duration(seconds: seconds));
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(milliseconds: 250), (t) {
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
      _startActuatorCooldown(4);
      _toast(
        sourceLabel != null
            ? '$sourceLabel — ${lock.name} ${next.value}!'
            : '${lock.name} ${next.value} · 4s cooldown',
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

  Future<void> _simulateBiometric(SmartLock lock, {bool isFace = false}) async {
    if (_scanningBiometric || _isToggling) return;
    setState(() => _scanningBiometric = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() => _scanningBiometric = false);
    await _handleToggle(
      lock,
      bypassDualAuth: true,
      sourceLabel: isFace ? '3D Face ID verified (99.8%)' : 'Touch ID verified',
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

  Future<void> _toggleIntercom(SmartLock lock) async {
    setState(() => _intercomActive = !_intercomActive);
    _toast(
      _intercomActive
          ? 'Two-way voice intercom active on "${lock.name}"'
          : 'Intercom muted',
    );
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
    if (lock.supports(LockCapability.faceId)) {
      modes.add(
        _QuickModeAction(
          label: 'Face ID',
          icon: Symbols.face_unlock_rounded,
          active: lock.features.faceIdEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(faceIdEnabled: !lock.features.faceIdEnabled),
            toastMessage:
                '3D Face ID ${!lock.features.faceIdEnabled ? 'enabled' : 'disabled'}',
          ),
        ),
      );
    }
    if (lock.supports(LockCapability.visionCam)) {
      modes.add(
        _QuickModeAction(
          label: '2K Cam',
          icon: Symbols.videocam_rounded,
          active: lock.features.cameraMotionEnabled,
          onTap: () => _updateFeature(
            lock,
            lock.features.copyWith(
              cameraMotionEnabled: !lock.features.cameraMotionEnabled,
            ),
            toastMessage:
                'Motion Cam ${!lock.features.cameraMotionEnabled ? 'armed' : 'paused'}',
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

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? SmartHomeColors.darkCard : Colors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(Symbols.arrow_back_rounded, size: 20),
            ),
          ),
        ),
        title: Column(
          children: [
            Text(
              widget.initialLock?.name ?? 'Smart Lock',
              style: textTheme.titleMedium?.copyWith(fontSize: 16),
            ),
            if (widget.initialLock != null)
              Text(
                widget.initialLock!.model.displayName,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark ? SmartHomeColors.darkCard : Colors.white,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                padding: EdgeInsets.zero,
                onPressed: () {
                  final lock = widget.initialLock;
                  _toast(
                    lock != null
                        ? '${lock.serial} · FW ${lock.firmware} · ${lock.model.protocol}'
                        : 'AES-256 encrypted',
                  );
                },
                icon: const Icon(Symbols.tune_rounded, size: 19),
              ),
            ),
          ),
        ],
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
            return const LoadingStateView(message: 'Syncing smart padlock...');
          }

          final lock = lockSnapshot.data;
          if (lock == null) {
            return const EmptyStateView(
              icon: Symbols.home_iot_device_rounded,
              title: 'Lock not found',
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
              ? '+12.4W'
              : lock.supports(LockCapability.visionCam)
                  ? '2K HDR'
                  : lock.supports(LockCapability.uwbProximity)
                      ? '${lock.features.proximityRangeMeters.toStringAsFixed(1)}m'
                      : lock.firmware;
          final rightStatLabel = lock.supports(LockCapability.solarCharge)
              ? 'Solar'
              : lock.supports(LockCapability.visionCam)
                  ? 'Camera'
                  : lock.supports(LockCapability.uwbProximity)
                      ? 'UWB Range'
                      : 'Firmware';

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
            children: [
              // 1. TOP 4 QUICK-MODE CIRCULAR PILLS (Ref #1 & #2!)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: quickModes.map((m) {
                  final activeBg = isDark
                      ? SmartHomeColors.darkLavender
                      : SmartHomeColors.seedLight;
                  final activeFg =
                      isDark ? const Color(0xFF140F24) : Colors.white;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GestureDetector(
                        onTap: _savingFeature ? null : m.onTap,
                        child: Column(
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 48,
                              decoration: BoxDecoration(
                                color: m.active
                                    ? activeBg
                                    : (isDark
                                        ? SmartHomeColors.darkCard
                                        : Colors.white),
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: m.active
                                    ? [
                                        BoxShadow(
                                          color: activeBg.withValues(alpha: 0.35),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: Icon(
                                  m.icon,
                                  size: 21,
                                  fill: m.active ? 1 : 0,
                                  color: m.active
                                      ? activeFg
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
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
              const SizedBox(height: 20),

              // 2. HERO RADIAL TICK-MARK DIAL CARD (Ref #1 + #2 + #3!)
              Container(
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
                decoration: BoxDecoration(
                  color: isDark ? SmartHomeColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: isDark
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x0D0F172A),
                            blurRadius: 24,
                            offset: Offset(0, 10),
                          ),
                        ],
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
                          // Elevated Inner White/Obsidian Dial Orb
                          Container(
                            width: 146,
                            height: 146,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF130F21)
                                  : Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: dialAccent.withValues(
                                    alpha: isDark ? 0.22 : 0.14,
                                  ),
                                  blurRadius: 24,
                                  spreadRadius: 2,
                                ),
                              ],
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
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              'Signal',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        // Big Glowing Circular Power / Lock Action Button
                        GestureDetector(
                          onTap: (_isToggling || cd > 0)
                              ? null
                              : () => _handleToggle(lock),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: cd > 0
                                  ? null
                                  : isDark
                                      ? null
                                      : LinearGradient(
                                          colors: lock.isLocked
                                              ? const [
                                                  Color(0xFFF59E0B),
                                                  Color(0xFFD97706),
                                                ]
                                              : const [
                                                  SmartHomeColors
                                                      .lightActiveTileStart,
                                                  SmartHomeColors
                                                      .lightActiveTileEnd,
                                                ],
                                        ),
                              color: cd > 0
                                  ? colorScheme.surfaceContainerHighest
                                  : isDark
                                      ? (lock.isLocked
                                          ? SmartHomeColors.darkLime
                                          : SmartHomeColors.darkLavender)
                                      : null,
                              boxShadow: cd > 0
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: (isDark
                                                ? SmartHomeColors.darkLime
                                                : dialAccent)
                                            .withValues(alpha: 0.4),
                                        blurRadius: 20,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                            ),
                            child: Center(
                              child: _isToggling
                                  ? SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.6,
                                        color: isDark
                                            ? const Color(0xFF140F24)
                                            : Colors.white,
                                      ),
                                    )
                                  : cd > 0
                                      ? Text(
                                          '${cd}s',
                                          style: textTheme.titleMedium,
                                        )
                                      : Icon(
                                          lock.isLocked
                                              ? Symbols.lock_open_right_rounded
                                              : Symbols.lock_rounded,
                                          size: 30,
                                          fill: lock.isLocked ? 0 : 1,
                                          color: isDark
                                              ? const Color(0xFF140F24)
                                              : Colors.white,
                                        ),
                            ),
                          ),
                        ),
                        Column(
                          children: [
                            Text(
                              rightStatValue,
                              style: textTheme.titleMedium?.copyWith(
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              rightStatLabel,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      cd > 0
                          ? 'Motor cooldown (${cd}s)...'
                          : (lock.isLocked
                              ? 'Tap orb to unlock · ${lock.serial}'
                              : 'Tap orb to lock · ${lock.serial}'),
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

              // 4. MODEL-SPECIFIC SMART HARDWARE CARDS
              // Halo Vision AI: Live 2K Doorbell Cam + 3D Face ID + Intercom
              if (lock.supports(LockCapability.visionCam)) ...[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF141328), Color(0xFF231D42)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '● LIVE · 2K HDR',
                              style: textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            lock.features.cameraMotionEnabled
                                ? 'AI Motion Armed'
                                : 'Motion Paused',
                            style: textTheme.bodySmall?.copyWith(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Column(
                          children: [
                            Icon(
                              Symbols.videocam_rounded,
                              size: 40,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${lock.room} · Entrance Clear',
                              style: textTheme.titleSmall?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'IR Night Vision Active · Wide 165° FOV',
                              style: textTheme.bodySmall?.copyWith(
                                color: Colors.white60,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: (!lock.features.faceIdEnabled ||
                                      _scanningBiometric ||
                                      cd > 0)
                                  ? null
                                  : () => _simulateBiometric(
                                        lock,
                                        isFace: true,
                                      ),
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.15),
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Symbols.face_unlock_rounded,
                                  size: 18),
                              label: Text(
                                _scanningBiometric ? 'Scanning' : '3D Face ID',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () => _toggleIntercom(lock),
                              style: FilledButton.styleFrom(
                                backgroundColor: _intercomActive
                                    ? SmartHomeColors.darkLime
                                    : Colors.white.withValues(alpha: 0.15),
                                foregroundColor: _intercomActive
                                    ? const Color(0xFF140F24)
                                    : Colors.white,
                              ),
                              icon: Icon(
                                _intercomActive
                                    ? Symbols.mic_rounded
                                    : Symbols.mic_none_rounded,
                                size: 18,
                              ),
                              label: Text(
                                _intercomActive ? 'Speaking' : 'Intercom',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Helios Solar Gate: Solar Harvest Card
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
                                '+12.4W Peak Sun · IP68 Weatherproof Seal OK',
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

              const SizedBox(height: 10),

              // 5. RECENT ACTIVITY TIMELINE (Latest 10)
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
                            'Tap the dial orb to lock or unlock this padlock.',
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
          color: isDark ? const Color(0xFF26203B) : SmartHomeColors.lightCanvas,
          shape: BoxShape.circle,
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
