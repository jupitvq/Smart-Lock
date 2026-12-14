import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_lock_mobile/models/lock_model.dart';
import 'package:smart_lock_mobile/widgets/battery_indicator.dart';
import 'package:smart_lock_mobile/widgets/state_views.dart';
import 'package:smart_lock_mobile/widgets/status_badge.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('SmartLock model', () {
    test('identifies low battery strictly below 20%', () {
      const low = SmartLock(
        id: '1',
        name: 'Server Room',
        serial: 'LK000123',
        status: LockStatus.locked,
        battery: 19,
        updatedAt: null,
      );
      const ok = SmartLock(
        id: '2',
        name: 'Warehouse',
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
