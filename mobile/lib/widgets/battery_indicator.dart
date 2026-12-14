import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';

class BatteryIndicator extends StatelessWidget {
  const BatteryIndicator({
    super.key,
    required this.battery,
    this.showBar = true,
  });

  final int battery;
  final bool showBar;

  @override
  Widget build(BuildContext context) {
    final clamped = battery.clamp(0, 100);
    final isLow = clamped < kLowBatteryThreshold;
    final isMedium = !isLow && clamped < 50;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color accentColor;
    final IconData icon;

    if (isLow) {
      accentColor = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
      icon = Icons.battery_alert_rounded;
    } else if (isMedium) {
      accentColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      icon = Icons.battery_3_bar_rounded;
    } else {
      accentColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
      icon = clamped >= 80
          ? Icons.battery_full_rounded
          : Icons.battery_5_bar_rounded;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: accentColor),
            const SizedBox(width: 4),
            Text(
              '$clamped%',
              style: TextStyle(
                color: accentColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            if (isLow) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 12,
                      color: accentColor,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      'Low',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 11,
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
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: clamped / 100,
              minHeight: 6,
              backgroundColor: isDark
                  ? const Color(0xFF1E293B)
                  : const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
        ],
      ],
    );
  }
}
