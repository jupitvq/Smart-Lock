import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';
import '../theme/app_theme.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
    this.large = false,
  });

  final LockStatus status;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLocked = status == LockStatus.locked;

    final bgColor = isLocked
        ? (isDark
            ? SmartHomeColors.lockedDarkBg
            : SmartHomeColors.lockedLightBg)
        : (isDark
            ? SmartHomeColors.unlockedDarkBg
            : SmartHomeColors.unlockedLightBg);

    final fgColor = isLocked
        ? (isDark
            ? SmartHomeColors.lockedDarkFg
            : SmartHomeColors.lockedLightFg)
        : (isDark
            ? SmartHomeColors.unlockedDarkFg
            : SmartHomeColors.unlockedLightFg);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 14 : 10,
        vertical: large ? 7 : 5,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLocked ? Symbols.lock_rounded : Symbols.lock_open_right_rounded,
            size: large ? 17 : 14,
            fill: isLocked ? 1 : 0,
            weight: 600,
            color: fgColor,
          ),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fgColor,
                  fontWeight: FontWeight.w600,
                  fontSize: large ? 13 : 11.5,
                ),
          ),
        ],
      ),
    );
  }
}
