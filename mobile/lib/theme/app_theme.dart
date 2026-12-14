import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class SmartHomeColors {
  // Unified calm Android Material 3 slate-blue palette (no clashing neon hues)
  static const Color seedLight = Color(0xFF2563EB);
  static const Color lightCanvas = Color(0xFFF6F7F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE5E7EB);
  static const Color lightSubtleSurface = Color(0xFFF1F5F9);

  // Kept for backward compatibility with screens using mint/active tokens
  static const Color lightMintSurface = Color(0xFFEFF4FF);
  static const Color lightMintFg = Color(0xFF1D4ED8);
  static const Color lightActiveTileStart = Color(0xFF2563EB);
  static const Color lightActiveTileEnd = Color(0xFF1D4ED8);

  // Subtle tinted locked tile (Google Home / Material You style)
  static const Color lockedTileLightBg = Color(0xFFF0F5FF);
  static const Color lockedTileLightBorder = Color(0xFFBFDBFE);
  static const Color lockedTileDarkBg = Color(0xFF172033);
  static const Color lockedTileDarkBorder = Color(0xFF2B3E63);

  // Dark Mode: Clean neutral dark slate (not overly purple/cyberpunk)
  static const Color seedDark = Color(0xFF60A5FA);
  static const Color darkCanvas = Color(0xFF0F1117);
  static const Color darkCard = Color(0xFF171A23);
  static const Color darkBorder = Color(0xFF262B38);
  static const Color darkLavender = Color(0xFF60A5FA);
  static const Color darkLime = Color(0xFF3B82F6);

  // Semantic locked (secured) tones
  static const Color lockedLightBg = Color(0xFFE8F5EE);
  static const Color lockedLightFg = Color(0xFF15803D);
  static const Color lockedDarkBg = Color(0xFF14291F);
  static const Color lockedDarkFg = Color(0xFF4ADE80);

  // Semantic unlocked (open) tones
  static const Color unlockedLightBg = Color(0xFFFEF3C7);
  static const Color unlockedLightFg = Color(0xFFB45309);
  static const Color unlockedDarkBg = Color(0xFF2E2312);
  static const Color unlockedDarkFg = Color(0xFFFBBF24);

  // Semantic low-battery / alert tones (<20%)
  static const Color dangerLightBg = Color(0xFFFEE2E2);
  static const Color dangerLightFg = Color(0xFFDC2626);
  static const Color dangerDarkBg = Color(0xFF33181B);
  static const Color dangerDarkFg = Color(0xFFF87171);
}

class AppTheme {
  static TextTheme _poppinsTextTheme(TextTheme base, Color onSurface) {
    final textTheme = GoogleFonts.poppinsTextTheme(base);
    return textTheme.copyWith(
      displaySmall: textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.6,
        height: 1.15,
        color: onSurface,
      ),
      headlineMedium: textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        height: 1.2,
        color: onSurface,
      ),
      headlineSmall: textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: onSurface,
      ),
      titleLarge: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: onSurface,
      ),
      titleMedium: textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      titleSmall: textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      labelLarge: textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      labelMedium: textTheme.labelMedium?.copyWith(
        fontWeight: FontWeight.w500,
      ),
    );
  }

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: SmartHomeColors.seedLight,
      brightness: Brightness.light,
      surface: SmartHomeColors.lightCanvas,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final textTheme = _poppinsTextTheme(base.textTheme, const Color(0xFF0F172A));

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: SmartHomeColors.lightCanvas,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: SmartHomeColors.lightCanvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: const Color(0xFF0F172A),
        titleTextStyle: textTheme.titleMedium,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: SmartHomeColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: SmartHomeColors.lightBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        elevation: 0,
        backgroundColor: SmartHomeColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: SmartHomeColors.seedLight.withValues(alpha: 0.12),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? SmartHomeColors.seedLight
                : const Color(0xFF64748B),
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? SmartHomeColors.seedLight
                : const Color(0xFF64748B),
          );
        }),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: const BorderSide(color: SmartHomeColors.lightBorder),
        labelStyle: textTheme.labelMedium,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SmartHomeColors.lightSurface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SmartHomeColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SmartHomeColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: SmartHomeColors.seedLight,
            width: 1.5,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: SmartHomeColors.seedDark,
      brightness: Brightness.dark,
      surface: SmartHomeColors.darkCanvas,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final textTheme = _poppinsTextTheme(base.textTheme, const Color(0xFFF1F5F9));

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: SmartHomeColors.darkCanvas,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: SmartHomeColors.darkCanvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: const Color(0xFFF1F5F9),
        titleTextStyle: textTheme.titleMedium,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: SmartHomeColors.darkCard,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: SmartHomeColors.darkBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        elevation: 0,
        backgroundColor: SmartHomeColors.darkCard,
        surfaceTintColor: Colors.transparent,
        indicatorColor: SmartHomeColors.seedDark.withValues(alpha: 0.18),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? SmartHomeColors.seedDark
                : const Color(0xFF94A3B8),
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? SmartHomeColors.seedDark
                : const Color(0xFF94A3B8),
          );
        }),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: const BorderSide(color: SmartHomeColors.darkBorder),
        labelStyle: textTheme.labelMedium,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SmartHomeColors.darkCard,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SmartHomeColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SmartHomeColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: SmartHomeColors.seedDark,
            width: 1.5,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController() : super(ThemeMode.light);

  void toggle(Brightness currentBrightness) {
    value = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
  }
}
