import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class SmartHomeColors {
  // Light Mode: Royal Periwinkle / Smart Blue (Ref #1 & #3) + Mint Teal (Ref #4)
  static const Color seedLight = Color(0xFF3D5CFF);
  static const Color lightCanvas = Color(0xFFF3F6FB);
  static const Color lightMintSurface = Color(0xFFE7F4F1);
  static const Color lightMintFg = Color(0xFF0E5A4F);
  static const Color lightActiveTileStart = Color(0xFF3E5BFF);
  static const Color lightActiveTileEnd = Color(0xFF637BFF);

  // Dark Mode: Deep Obsidian Violet + Electric Lavender + Acid Lime (Ref #2)
  static const Color seedDark = Color(0xFFA78BFA);
  static const Color darkCanvas = Color(0xFF0C0A15);
  static const Color darkCard = Color(0xFF1A1629);
  static const Color darkLavender = Color(0xFFA68CFF);
  static const Color darkLime = Color(0xFFD9F66A);

  // Semantic locked (secured) tones
  static const Color lockedLightBg = Color(0xFFE4F4EE);
  static const Color lockedLightFg = Color(0xFF0F6B56);
  static const Color lockedDarkBg = Color(0xFF1A2E28);
  static const Color lockedDarkFg = Color(0xFF7CE8C4);

  // Semantic unlocked (active open) tones
  static const Color unlockedLightBg = Color(0xFFFFF4DE);
  static const Color unlockedLightFg = Color(0xFFB45309);
  static const Color unlockedDarkBg = Color(0xFF332614);
  static const Color unlockedDarkFg = Color(0xFFFCD34D);

  // Semantic low-battery / alert tones
  static const Color dangerLightBg = Color(0xFFFEE8E7);
  static const Color dangerLightFg = Color(0xFFD92D20);
  static const Color dangerDarkBg = Color(0xFF3B1A22);
  static const Color dangerDarkFg = Color(0xFFF97066);
}

class AppTheme {
  static TextTheme _poppinsTextTheme(TextTheme base, Color onSurface) {
    final textTheme = GoogleFonts.poppinsTextTheme(base);
    return textTheme.copyWith(
      displaySmall: textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        height: 1.12,
        color: onSurface,
      ),
      headlineMedium: textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.18,
        color: onSurface,
      ),
      headlineSmall: textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.35,
        color: onSurface,
      ),
      titleLarge: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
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
        fontWeight: FontWeight.w600,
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
    final textTheme = _poppinsTextTheme(base.textTheme, const Color(0xFF111827));

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: SmartHomeColors.lightCanvas,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: SmartHomeColors.lightCanvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: const Color(0xFF111827),
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        side: BorderSide.none,
        labelStyle: textTheme.labelMedium,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(
            color: SmartHomeColors.seedLight,
            width: 1.6,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
    final textTheme = _poppinsTextTheme(base.textTheme, const Color(0xFFF5F3FF));

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: SmartHomeColors.darkCanvas,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: SmartHomeColors.darkCanvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: const Color(0xFFF5F3FF),
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: SmartHomeColors.darkCard,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        side: BorderSide.none,
        labelStyle: textTheme.labelMedium,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SmartHomeColors.darkCard,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(
            color: SmartHomeColors.darkLavender,
            width: 1.6,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
