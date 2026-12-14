import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_lock_mobile/models/alert_model.dart';
import 'package:smart_lock_mobile/models/lock_model.dart';
import 'package:smart_lock_mobile/widgets/battery_indicator.dart';
import 'package:smart_lock_mobile/widgets/state_views.dart';
import 'package:smart_lock_mobile/widgets/status_badge.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('SmartPadlock model & hardware capabilities', () {
    test('identifies low battery strictly below 20%', () {
      const low = SmartLock(
        id: '1',
        name: 'Server Cage Rack B',
        serial: 'LK000123',
        status: LockStatus.locked,
        battery: 19,
        updatedAt: null,
      );
      const ok = SmartLock(
        id: '2',
        name: 'Warehouse Main Gate',
        serial: 'LK000124',
        status: LockStatus.unlocked,
        battery: 20,
        updatedAt: null,
      );

      expect(low.isLowBattery, isTrue);
      expect(ok.isLowBattery, isFalse);
      expect(low.status.toggled, LockStatus.unlocked);
      expect(ok.status.toggled, LockStatus.locked);
    });

    test('each padlock model exposes distinct capabilities and valid serials',
        () {
      expect(LockModelType.coreMini.supports(LockCapability.findBeep), isTrue);
      expect(
        LockModelType.coreMini.supports(LockCapability.uwbProximity),
        isFalse,
      );
      expect(
        LockModelType.uwbShackle.supports(LockCapability.uwbProximity),
        isTrue,
      );
      expect(
        LockModelType.titanVault.supports(LockCapability.dualAuth),
        isTrue,
      );
      expect(
        LockModelType.bioPadlock.supports(LockCapability.guestPin),
        isTrue,
      );
      expect(
        LockModelType.cargoScan.supports(LockCapability.dropSensor),
        isTrue,
      );
      expect(
        LockModelType.solarPadlock.supports(LockCapability.solarCharge),
        isTrue,
      );

      final discovered = discoverNearbyMockLocks();
      expect(discovered.length, 6);
      for (final d in discovered) {
        expect(d.factoryName, d.model.displayName);
        expect(RegExp(r'^LK[0-9]{6}$').hasMatch(d.serial), isTrue);
      }
    });

    test('detects available OTA firmware updates via semver comparison', () {
      expect(isFirmwareUpdateAvailable('v4.2.1', 'v4.3.0'), isTrue);
      expect(isFirmwareUpdateAvailable('v3.9.0', 'v4.0.0'), isTrue);
      expect(isFirmwareUpdateAvailable('v4.3.0', 'v4.3.0'), isFalse);
      expect(isFirmwareUpdateAvailable('v4.3.1', 'v4.3.0'), isFalse);

      const outdated = SmartLock(
        id: 'fw1',
        name: 'North Gate',
        serial: 'LK000101',
        status: LockStatus.locked,
        battery: 80,
        model: LockModelType.uwbShackle,
        firmware: 'v4.2.1',
        updatedAt: null,
      );
      const upToDate = SmartLock(
        id: 'fw2',
        name: 'South Gate',
        serial: 'LK000102',
        status: LockStatus.locked,
        battery: 80,
        model: LockModelType.uwbShackle,
        firmware: 'v4.3.0',
        updatedAt: null,
      );

      expect(outdated.hasFirmwareUpdate, isTrue);
      expect(upToDate.hasFirmwareUpdate, isFalse);
      expect(describeSignalQuality(-38), 'Excellent');
      expect(describeSignalQuality(-58), 'Good');
      expect(describeSignalQuality(-72), 'Fair');
      expect(describeSignalQuality(-82), 'Weak');
    });

    test('builds security, offline, battery, and system alerts with preferences',
        () {
      const locks = [
        SmartLock(
          id: 'a1',
          name: 'Cargo Container #04',
          serial: 'LK000208',
          status: LockStatus.locked,
          battery: 9,
          model: LockModelType.cargoScan,
          firmware: 'v3.6.0',
          signalStrength: -80,
          online: false,
          failedAttempts: 3,
          tamperAlert: true,
          tamperReason: 'Shackle shock detected',
          updatedAt: null,
        ),
      ];

      final all = buildPadlockAlerts(locks);
      expect(all.any((a) => a.id == 'a1:tamper'), isTrue);
      expect(all.any((a) => a.id == 'a1:failed-code'), isTrue);
      expect(all.any((a) => a.id == 'a1:offline'), isTrue);
      expect(all.any((a) => a.id == 'a1:battery'), isTrue);
      expect(all.any((a) => a.id == 'a1:firmware'), isTrue);
      expect(all.first.severity, AlertSeverity.critical);

      final securityOnly = buildPadlockAlerts(
        locks,
        prefs: const AlertPreferences(
          security: true,
          offline: false,
          battery: false,
          system: false,
        ),
      );
      expect(securityOnly.length, 2);
      expect(
        securityOnly.every((a) => a.category == AlertCategory.security),
        isTrue,
      );
    });
  });

  group('UI widgets', () {
    testWidgets('BatteryIndicator shows Low warning badge under 20%',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BatteryIndicator(battery: 14)),
        ),
      );
      expect(find.text('14%'), findsOneWidget);
      expect(find.text('Low'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BatteryIndicator(battery: 65)),
        ),
      );
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('Low'), findsNothing);
    });

    testWidgets('StatusBadge renders Locked and Unlocked labels',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                StatusBadge(status: LockStatus.locked),
                StatusBadge(status: LockStatus.unlocked),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Locked'), findsOneWidget);
      expect(find.text('Unlocked'), findsOneWidget);
    });

    testWidgets('ErrorStateView renders network icon and triggers retry',
        (tester) async {
      var retried = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ErrorStateView(
              title: 'No internet connection',
              message: 'Check your connection.',
              isNetworkError: true,
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Symbols.wifi_off_rounded), findsOneWidget);
      await tester.tap(find.text('Try Again'));
      expect(retried, isTrue);
    });
  });
}
