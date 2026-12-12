import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const Color surfaceBase = Color(0xFFF7F5F0);
  static const Color surfaceRaised = Color(0xFFFFFFFF);
  static const Color inkPrimary = Color(0xFF13231F);
  static const Color inkSecondary = Color(0xFF4A5A55);
  static const Color inkOnPrimary = Color(0xFFFFFFFF);
  static const Color borderHairline = Color(0xFFE2DED5);
  static const Color primary = Color(0xFF0B6B50);
  static const Color primarySoft = Color(0xFFE3F3EC);
  static const Color statusTaken = Color(0xFF0B6B50);
  static const Color statusTakenBg = Color(0xFFE3F3EC);
  static const Color statusPending = Color(0xFF7A4E00);
  static const Color statusPendingBg = Color(0xFFFFF3D6);
  static const Color statusMissed = Color(0xFFB42318);
  static const Color statusMissedBg = Color(0xFFFDE8E6);
  static const Color danger = Color(0xFFB42318);
  static const Color alarmSurface = Color(0xFF0B3D30);
  static const Color alarmInk = Color(0xFFFFFFFF);
  static const Color alarmInkSoft = Color(0xFFC9E8DC);
  static const Color alarmConfirm = Color(0xFF3DDC84);
  static const Color alarmConfirmInk = Color(0xFF06231A);
}

abstract final class AppSpacing {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;
  static const double s7 = 48;
  static const double screenMargin = s4;
  static const double parentScreenMargin = s5;
  static const double touchMin = 48;
  static const double parentTouchMin = 96;

  static const double maxContentWidth = 600;
}

abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 14;
  static const double lg = 22;
  static const double full = 9999;
}

abstract final class AppTypography {
  static const String fontFamily = 'IBMPlexSansArabic';

  static const TextStyle headline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 1.35,
  );
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );
  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
  static const TextStyle parentDisplay = TextStyle(
    fontFamily: fontFamily,
    fontSize: 44,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const TextStyle parentTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );
  static const TextStyle parentBody = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );
  static const TextStyle parentButton = TextStyle(
    fontFamily: fontFamily,
    fontSize: 36,
    fontWeight: FontWeight.w800,
    height: 1.1,
  );
}

abstract final class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.inkOnPrimary,
      surface: AppColors.surfaceBase,
      onSurface: AppColors.inkPrimary,
      error: AppColors.danger,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: AppTypography.fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.surfaceBase,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surfaceBase,
        foregroundColor: AppColors.inkPrimary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          height: 1.35,
          color: AppColors.inkPrimary,
        ),
      ),
      textTheme:
          const TextTheme(
            headlineMedium: AppTypography.headline,
            titleLarge: AppTypography.title,
            bodyLarge: AppTypography.body,
            bodyMedium: AppTypography.body,
            labelLarge: AppTypography.label,
          ).apply(
            bodyColor: AppColors.inkPrimary,
            displayColor: AppColors.inkPrimary,
          ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.inkOnPrimary,
          minimumSize: const Size.fromHeight(AppSpacing.touchMin),
          shape: buttonShape,
          textStyle: AppTypography.label,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size.fromHeight(AppSpacing.touchMin),
          shape: buttonShape,
          side: const BorderSide(color: AppColors.primary),
          textStyle: AppTypography.label,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.inkPrimary,
          minimumSize: const Size(AppSpacing.touchMin, AppSpacing.touchMin),
          shape: buttonShape,
          textStyle: AppTypography.label,
        ),
      ),
    );
  }
}
