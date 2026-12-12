import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The PoseMe brand palette from the supplied reference sheet.
///
/// The palette is deliberately small: four brand colours plus a handful of
/// warm neutrals. Keeping every surface on this palette is what gives the app
/// its calm, editorial feel.
class AppColors {
  AppColors._();

  // Reference palette.
  static const Color almondCream = Color(0xFFF5EADC);
  static const Color blushPetal = Color(0xFFFFD7DB);
  static const Color dustyRose = Color(0xFFE18498);
  static const Color espressoBrown = Color(0xFF402E2A);

  // Warm supporting neutrals derived from the reference palette.
  static const Color white = Color(0xFFFFFFFF);
  static const Color creamDeep = Color(0xFFEADBC8);
  static const Color roseDeep = Color(0xFFC96B82);
  static const Color mutedBrown = Color(0xFF8C756C);
  static const Color hairline = Color(0xFFE9D8CE);
  static const Color cardShadow = Color(0x1A402E2A);
  static const Color scrim = Color(0x8A2A1F1C);

  // Glass surfaces.
  static const Color glassLight = Color(0x52FFF9F3);
  static const Color glassBorder = Color(0x80FFFFFF);
  static const Color glassDark = Color(0x661E1512);

  // Backwards-compatible aliases used by the original screens. They now
  // resolve to the new palette so old and new surfaces stay consistent.
  static const Color primaryPink = dustyRose;
  static const Color brightRose = dustyRose;
  static const Color lightBlush = blushPetal;
  static const Color background = almondCream;
  static const Color softLavender = blushPetal;
  static const Color text = espressoBrown;
  static const Color secondaryText = mutedBrown;
}

/// Shared spacing / sizing values on a 4-and-8 point rhythm.
class AppDimens {
  AppDimens._();

  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 20;
  static const double space6 = 24;
  static const double space8 = 32;
  static const double space10 = 40;

  static const double radiusCard = 24;
  static const double radiusImage = 28;
  static const double radiusButton = 18;
  static const double radiusChip = 999;

  static const double screenPadding = 20;
  static const double sectionGap = 24;
  static const double minTouchTarget = 44;
}

/// Centralised text styles. Plus Jakarta Sans is bundled with the app so
/// typography is identical on every device and works offline.
class AppTextStyles {
  AppTextStyles._();

  static const String fontFamily = 'PlusJakartaSans';

  static const TextStyle display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.espressoBrown,
    height: 1.18,
    letterSpacing: -0.6,
  );

  static const TextStyle heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.espressoBrown,
    height: 1.24,
    letterSpacing: -0.35,
  );

  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.espressoBrown,
    height: 1.3,
    letterSpacing: -0.2,
  );

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.mutedBrown,
    height: 1.5,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.espressoBrown,
    height: 1.45,
  );

  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.white,
    letterSpacing: 0.1,
  );

  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: AppColors.dustyRose,
    letterSpacing: 1.1,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.mutedBrown,
    height: 1.4,
  );
}

/// Builds the global [ThemeData] for PoseMe.
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: AppColors.dustyRose,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.blushPetal,
      onPrimaryContainer: AppColors.espressoBrown,
      secondary: AppColors.espressoBrown,
      onSecondary: AppColors.almondCream,
      secondaryContainer: AppColors.blushPetal,
      onSecondaryContainer: AppColors.espressoBrown,
      surface: AppColors.white,
      onSurface: AppColors.espressoBrown,
      surfaceContainerHighest: AppColors.blushPetal,
      outline: AppColors.hairline,
      outlineVariant: AppColors.creamDeep,
      error: Color(0xFFB3261E),
      onError: AppColors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      fontFamily: AppTextStyles.fontFamily,
      scaffoldBackgroundColor: AppColors.almondCream,
      colorScheme: scheme,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: AppTextStyles.fontFamily,
        bodyColor: AppColors.espressoBrown,
        displayColor: AppColors.espressoBrown,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.almondCream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: AppColors.espressoBrown),
        titleTextStyle: TextStyle(
          fontFamily: AppTextStyles.fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.espressoBrown,
          letterSpacing: -0.2,
        ),
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.hairline,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.espressoBrown,
        contentTextStyle: const TextStyle(
          fontFamily: AppTextStyles.fontFamily,
          color: AppColors.almondCream,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.white
              : AppColors.creamDeep,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.dustyRose
              : AppColors.blushPetal,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.dustyRose,
        inactiveTrackColor: AppColors.blushPetal,
        thumbColor: AppColors.dustyRose,
        overlayColor: AppColors.dustyRose.withValues(alpha: 0.12),
        trackHeight: 4,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.dustyRose,
        linearTrackColor: AppColors.blushPetal,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.almondCream,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.almondCream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.almondCream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: AppTextStyles.title,
        contentTextStyle: AppTextStyles.body,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.dustyRose,
          foregroundColor: AppColors.white,
          minimumSize: const Size(44, 52),
          textStyle: AppTextStyles.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusButton),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.dustyRose,
          textStyle: AppTextStyles.bodyStrong.copyWith(color: AppColors.dustyRose),
          minimumSize: const Size(44, 44),
        ),
      ),
    );
  }
}
