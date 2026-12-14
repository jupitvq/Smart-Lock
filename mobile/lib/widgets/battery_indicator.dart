import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../theme/app_theme.dart';

class BatteryIndicator extends StatelessWidget {
  const BatteryIndicator({
    super.key,
    required this.battery,
    this.showBar = true,
    this.compact = false,
  });

  final int battery;
  final bool showBar;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final clamped = battery.clamp(0, 100);
    final isLow = clamped < kLowBatteryThreshold;
    final isMedium = !isLow && clamped < 50;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color accentColor;
    final Color chipBg;
    final IconData icon;

    if (isLow) {
      accentColor =
          isDark ? SmartHomeColors.dangerDarkFg : SmartHomeColors.dangerLightFg;
      chipBg =
          isDark ? SmartHomeColors.dangerDarkBg : SmartHomeColors.dangerLightBg;
      icon = Symbols.battery_alert_rounded;
    } else if (isMedium) {
      accentColor = isDark
          ? SmartHomeColors.unlockedDarkFg
          : SmartHomeColors.unlockedLightFg;
      chipBg = isDark
          ? SmartHomeColors.unlockedDarkBg
          : SmartHomeColors.unlockedLightBg;
      icon = Symbols.battery_3_bar_rounded;
    } else {
      accentColor =
          isDark ? SmartHomeColors.lockedDarkFg : SmartHomeColors.lockedLightFg;
      chipBg =
          isDark ? SmartHomeColors.lockedDarkBg : SmartHomeColors.lockedLightBg;
      icon = clamped >= 85
          ? Symbols.battery_full_rounded
          : Symbols.battery_5_bar_rounded;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: compact ? 16 : 19,
              fill: isLow ? 1 : 0,
              weight: 600,
              color: accentColor,
            ),
            const SizedBox(width: 4),
            Text(
              '$clamped%',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                    fontSize: compact ? 12 : 13.5,
                  ),
            ),
            if (isLow) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: chipBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Symbols.warning_rounded,
                      size: 12,
                      fill: 1,
                      color: accentColor,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      'Low',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: accentColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        if (showBar) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: clamped / 100,
              minHeight: 7,
              backgroundColor: isDark
                  ? const Color(0xFF263042)
                  : const Color(0xFFE7EDF5),
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
        ],
      ],
    );
  }
}
