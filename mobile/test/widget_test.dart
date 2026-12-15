import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_lock_mobile/models/activity_model.dart';
import 'package:smart_lock_mobile/models/alert_model.dart';
import 'package:smart_lock_mobile/models/automation_model.dart';
import 'package:smart_lock_mobile/models/lock_model.dart';
import 'package:smart_lock_mobile/services/app_update_service.dart';
import 'package:smart_lock_mobile/widgets/battery_indicator.dart';
import 'package:smart_lock_mobile/widgets/skeleton_views.dart';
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

    test('computes model-specific hardware component health statuses', () {
      const uwb = SmartLock(
        id: 'hw-uwb',
        name: 'Warehouse Main Gate',
        serial: 'LK000101',
        status: LockStatus.locked,
        battery: 88,
        model: LockModelType.uwbShackle,
        updatedAt: null,
      );
      const solar = SmartLock(
        id: 'hw-solar',
        name: 'Roof Generator Hatch',
        serial: 'LK000102',
        status: LockStatus.locked,
        battery: 8,
        model: LockModelType.solarPadlock,
        online: false,
        tamperAlert: true,
        updatedAt: null,
      );
      const titan = SmartLock(
        id: 'hw-titan',
        name: 'Server Cage Rack B',
        serial: 'LK000103',
        status: LockStatus.locked,
        battery: 95,
        model: LockModelType.titanVault,
        updatedAt: null,
      );

      final uwbParts = getHardwareComponents(uwb);
      expect(uwbParts.any((c) => c.id == 'battery-cell'), isTrue);
      expect(uwbParts.any((c) => c.id == 'uwb-chip'), isTrue);
      expect(uwbParts.any((c) => c.id == 'solar-panel'), isFalse);

      final solarParts = getHardwareComponents(solar);
      expect(solarParts.any((c) => c.id == 'solar-panel'), isTrue);
      expect(
        solarParts.firstWhere((c) => c.id == 'battery-cell').level,
        ComponentHealthLevel.critical,
      );
      expect(
        solarParts.firstWhere((c) => c.id == 'shackle-motor').level,
        ComponentHealthLevel.critical,
      );
      expect(
        solarParts.firstWhere((c) => c.id == 'ip68-moisture').level,
        ComponentHealthLevel.critical,
      );

      final titanParts = getHardwareComponents(titan);
      expect(titanParts.any((c) => c.id == 'boron-shackle'), isTrue);
      expect(titanParts.any((c) => c.id == 'siren-driver'), isTrue);
      expect(titanParts.any((c) => c.id == 'lorawan'), isTrue);
    });

    test('serializes SharedAccessEntry and tracks read notifications', () {
      const entry = SharedAccessEntry(
        id: 'shr-1',
        name: 'Dina Pratama',
        email: 'dina@example.com',
        role: 'admin',
        expiresLabel: 'Permanent',
        grantedAt: '2026-12-14T10:00:00Z',
      );
      final restored = SharedAccessEntry.fromMap(entry.toMap());
      expect(restored.id, 'shr-1');
      expect(restored.name, 'Dina Pratama');
      expect(restored.email, 'dina@example.com');
      expect(restored.roleLabel, 'Admin');
      expect(restored.expiresLabel, 'Permanent');

      final controller = ReadNotificationsController();
      expect(controller.isRead('a1:tamper'), isFalse);
      controller.markRead('a1:tamper');
      expect(controller.isRead('a1:tamper'), isTrue);
      controller.toggleRead('a1:tamper');
      expect(controller.isRead('a1:tamper'), isFalse);
      controller.markAllRead(const ['a1:tamper', 'a1:offline']);
      expect(controller.isRead('a1:tamper'), isTrue);
      expect(controller.isRead('a1:offline'), isTrue);
      controller.dispose();
    });

    test('sorts comprehensive LockActivity logs across all sort modes', () {
      final t1 = DateTime(2026, 12, 14, 8, 0);
      final t2 = DateTime(2026, 12, 14, 12, 0);
      final t3 = DateTime(2026, 12, 14, 18, 0);
      final items = [
        LockActivity(
          id: '1',
          action: LockStatus.unlocked,
          by: 'u1',
          createdAt: t1,
          method: ActivityMethod.pin,
          source: ActivitySource.padlock,
          actorName: 'Zara Courier',
        ),
        LockActivity(
          id: '2',
          action: LockStatus.locked,
          by: 'u1',
          createdAt: t3,
          method: ActivityMethod.automation,
          source: ActivitySource.automation,
          actorName: 'Night Lockout Guard',
        ),
        LockActivity(
          id: '3',
          action: LockStatus.unlocked,
          by: 'u1',
          createdAt: t2,
          method: ActivityMethod.manual,
          source: ActivitySource.web,
          actorName: 'Alex Operator',
        ),
      ];

      expect(
        sortActivities(items, ActivitySortOrder.newestFirst).map((e) => e.id),
        ['2', '3', '1'],
      );
      expect(
        sortActivities(items, ActivitySortOrder.oldestFirst).map((e) => e.id),
        ['1', '3', '2'],
      );
      expect(
        sortActivities(items, ActivitySortOrder.lockedFirst).first.id,
        '2',
      );
      expect(
        sortActivities(items, ActivitySortOrder.unlockedFirst).last.id,
        '2',
      );
      expect(
        sortActivities(items, ActivitySortOrder.actorAsc).map((e) => e.id),
        ['3', '2', '1'],
      );
      expect(
        sortActivities(items, ActivitySortOrder.methodAsc).first.method,
        ActivityMethod.pin,
      );

      final multiDay = [
        LockActivity(
          id: 'd1',
          action: LockStatus.locked,
          by: 'u1',
          createdAt: DateTime(2026, 12, 10, 9, 0),
        ),
        LockActivity(
          id: 'd2',
          action: LockStatus.unlocked,
          by: 'u1',
          createdAt: DateTime(2026, 12, 12, 15, 30),
        ),
        LockActivity(
          id: 'd3',
          action: LockStatus.locked,
          by: 'u1',
          createdAt: DateTime(2026, 12, 14, 21, 0),
        ),
      ];
      final singleDay = filterActivitiesByDateRange(
        multiDay,
        DateTime(2026, 12, 12),
        DateTime(2026, 12, 12),
      );
      expect(singleDay.map((e) => e.id), ['d2']);
      final rangeDays = filterActivitiesByDateRange(
        multiDay,
        DateTime(2026, 12, 11),
        DateTime(2026, 12, 14),
      );
      expect(rangeDays.map((e) => e.id), ['d2', 'd3']);
    });

    test('evaluates scheduled and IF-WHEN-THEN overnight automations', () {
      final overnightRule = LockAutomationRule(
        id: 'auto-night',
        name: 'Night Lockout Guard',
        kind: AutomationKind.conditional,
        enabled: true,
        days: kAllDays,
        timeMode: AutomationTimeMode.timeWindow,
        startTime: '22:00',
        endTime: '06:00',
        condition: AutomationCondition.isUnlocked,
        action: AutomationAction.lock,
        createdAt: '2026-12-14T00:00:00Z',
      );

      final restored = LockAutomationRule.fromMap(overnightRule.toMap());
      expect(restored.id, 'auto-night');
      expect(restored.endTime, '06:00');
      expect(
        describeAutomationRule(restored),
        contains('IF Padlock is unlocked'),
      );

      const unlockedLock = SmartLock(
        id: 'l-open',
        name: 'Loading Bay Shutter',
        serial: 'LK000422',
        status: LockStatus.unlocked,
        battery: 64,
        updatedAt: null,
      );
      const lockedLock = SmartLock(
        id: 'l-closed',
        name: 'Warehouse Main Gate',
        serial: 'LK000101',
        status: LockStatus.locked,
        battery: 92,
        updatedAt: null,
      );

      // 23:30 is inside 22:00-06:00 overnight window
      final lateNight = DateTime(2026, 12, 14, 23, 30);
      final earlyMorning = DateTime(2026, 12, 15, 4, 15);
      final midday = DateTime(2026, 12, 14, 13, 0);

      expect(
        evaluateAutomationRule(overnightRule, unlockedLock, now: lateNight)
            .readyToTrigger,
        isTrue,
      );
      expect(
        evaluateAutomationRule(overnightRule, unlockedLock, now: earlyMorning)
            .readyToTrigger,
        isTrue,
      );
      expect(
        evaluateAutomationRule(overnightRule, unlockedLock, now: midday)
            .readyToTrigger,
        isFalse,
      );
      expect(
        evaluateAutomationRule(overnightRule, lockedLock, now: lateNight)
            .readyToTrigger,
        isFalse,
      );
    });

    test('parses AppUpdateManifest and detects newer versions & builds', () {
      final manifest = AppUpdateManifest.fromJson(const {
        'latestVersion': '1.2.0',
        'buildNumber': 3,
        'minSupportedVersion': '1.0.0',
        'forceUpdate': false,
        'releaseDate': '2026-12-20',
        'downloadUrl': 'https://github.com/jupitvq/Smart-Lock/releases/latest',
        'apkAssetName': 'smart-lock-manager.apk',
        'changelog': ['Shimmer skeletons', 'Auto update checker'],
      });

      expect(manifest.latestVersion, '1.2.0');
      expect(manifest.changelog.length, 2);
      expect(
        isAppUpdateAvailable(
          currentVersion: '1.1.0',
          currentBuildNumber: 2,
          manifest: manifest,
        ),
        isTrue,
      );
      expect(
        isAppUpdateAvailable(
          currentVersion: '1.2.0',
          currentBuildNumber: 2,
          manifest: manifest,
        ),
        isTrue,
      );
      expect(
        isAppUpdateAvailable(
          currentVersion: '1.2.0',
          currentBuildNumber: 3,
          manifest: manifest,
        ),
        isFalse,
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

    testWidgets('PadlockListSkeleton renders animated shimmer placeholders',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PadlockListSkeleton()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SkeletonBox), findsWidgets);
    });
  });
}
