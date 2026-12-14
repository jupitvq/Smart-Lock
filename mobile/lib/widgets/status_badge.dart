import 'package:material_ui/material_ui.dart';

import '../models/lock_model.dart';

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

    final Color bgColor;
    final Color fgColor;
    final Color borderColor;

    if (isLocked) {
      bgColor = isDark
          ? const Color(0xFF064E3B).withValues(alpha: 0.45)
          : const Color(0xFFECFDF5);
      fgColor = isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857);
      borderColor = isDark
          ? const Color(0xFF10B981).withValues(alpha: 0.4)
          : const Color(0xFFA7F3D0);
    } else {
      bgColor = isDark
          ? const Color(0xFF78350F).withValues(alpha: 0.45)
          : const Color(0xFFFFFBEB);
      fgColor = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
      borderColor = isDark
          ? const Color(0xFFF59E0B).withValues(alpha: 0.4)
          : const Color(0xFFFDE68A);
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 10,
        vertical: large ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
            size: large ? 16 : 14,
            color: fgColor,
          ),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              color: fgColor,
              fontWeight: FontWeight.w600,
              fontSize: large ? 13 : 12,
            ),
          ),
        ],
      ),
    );
  }
}
