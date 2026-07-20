import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_theme.dart';
import 'koshvio_text.dart';

class KoshvioTheme {
  KoshvioTheme._();

  static ThemeData setTheme(BuildContext context) {
    final textTheme = GoogleFonts.poppinsTextTheme(
      ThemeData(brightness: Brightness.light).textTheme,
    );
    return ThemeData(
      useMaterial3: true,
      primaryColor: AppColors.primary,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.card,
        error: AppColors.danger,
      ),
      scaffoldBackgroundColor: AppColors.background,
      cardColor: AppColors.card,
      dividerColor: AppColors.border,
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w800,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textSecondary,
        ),
      ),

      // Build from a fresh light ThemeData (not the ambient theme) so its
      // TextStyle `inherit` flags match the dark theme's — otherwise animating
      // between the two on a themeMode switch throws "Failed to interpolate
      // TextStyles with different inherit values".
      textTheme: textTheme,

      textSelectionTheme: TextSelectionThemeData(
        selectionColor: AppColors.primary.withValues(alpha: 0.3),
        selectionHandleColor: AppColors.primary,
      ),

      bottomAppBarTheme: const BottomAppBarThemeData(
        color: AppColors.card,
        elevation: 10,
        shadowColor: AppColors.cardShadow,
        surfaceTintColor: Colors.transparent,
      ),

      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.card,

        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,

        selectedLabelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w400,
          color: AppColors.textSecondary,
        ),

        selectedIconTheme: IconThemeData(color: AppColors.primary, size: 24),
        unselectedIconTheme: IconThemeData(
          color: AppColors.textSecondary,
          size: 22,
        ),

        showUnselectedLabels: true,

        elevation: 12,

        type: BottomNavigationBarType.fixed,
      ),

      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.background,
        centerTitle: true,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        titleTextStyle: textTheme.headlineSmall?.copyWith(
          fontSize: AppFontSizes.headingSmall,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 3,
        focusElevation: 4,
        hoverElevation: 4,
        highlightElevation: 2,
        iconSize: 20,
        shape: const StadiumBorder(),
        extendedPadding: const EdgeInsets.symmetric(horizontal: 18),
        extendedTextStyle: GoogleFonts.poppins(
          color: Colors.white,
          fontSize: AppFontSizes.bodyTextMedium,
          fontWeight: FontWeight.w700,
        ),
      ),

      elevatedButtonTheme: _elevatedButtonTheme(textTheme),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: const TextStyle(
            fontSize: AppFontSizes.bodyTextMedium,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        hintStyle: const TextStyle(color: AppColors.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.primary),
        ),
      ),

      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.danger,
        contentTextStyle: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
      ),

      iconTheme: const IconThemeData(color: AppColors.textSecondary),

      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,

      // Forces iOS-style ‹ back arrow and swipe-back on all platforms.
      platform: TargetPlatform.iOS,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  /// Dark counterpart of [setTheme]. Consumed app-wide via
  /// `MaterialApp.darkTheme` + a persisted [themeMode]. Surfaces that read
  /// `Theme.of(context)` / `colorScheme` (the admin panel) adapt automatically.
  static ThemeData setDarkTheme(BuildContext context) {
    final textTheme = GoogleFonts.poppinsTextTheme(
      ThemeData(brightness: Brightness.dark).textTheme,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: AppColors.primaryOnDark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.dark,
        primary: AppColors.primaryOnDark,
        surface: AppColors.cardDark,
        onSurface: AppColors.textPrimaryDark,
        error: AppColors.danger,
      ),
      scaffoldBackgroundColor: AppColors.backgroundDark,
      cardColor: AppColors.cardDark,
      dividerColor: AppColors.borderDark,
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.cardDark,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: AppColors.textPrimaryDark,
          fontWeight: FontWeight.w800,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textSecondaryDark,
        ),
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.backgroundDark,
        centerTitle: true,
        iconTheme: const IconThemeData(color: AppColors.textPrimaryDark),
        titleTextStyle: textTheme.headlineSmall?.copyWith(
          fontSize: AppFontSizes.headingSmall,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimaryDark,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceDark,
        hintStyle: const TextStyle(color: AppColors.mutedDark),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.primaryOnDark),
        ),
      ),
      elevatedButtonTheme: _elevatedButtonTheme(
        textTheme,
        backgroundColor: AppColors.primaryOnDark,
      ),
      iconTheme: const IconThemeData(color: AppColors.textSecondaryDark),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      platform: TargetPlatform.iOS,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
    return base;
  }

  static ElevatedButtonThemeData _elevatedButtonTheme(
    TextTheme textTheme, {
    Color backgroundColor = AppColors.primary,
  }) {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        disabledBackgroundColor: AppColors.muted,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: textTheme.labelLarge?.copyWith(
          fontSize: AppFontSizes.bodyTextLarge,
        ),
      ),
    );
  }

  static ElevatedButtonThemeData getElevatedButtonTheme(
    BuildContext context, {
    Color? backgroundColor,
    double? radius,
    double? fontSize,
  }) {
    backgroundColor ??= AppColors.primary;
    radius ??= 8;
    fontSize ??= AppFontSizes.bodyTextLarge;

    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        disabledBackgroundColor: AppColors.muted,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        textStyle: Theme.of(
          context,
        ).textTheme.labelLarge!.copyWith(fontSize: fontSize),
      ),
    );
  }

  static KoshvioTextTheme getTextTheme(
    BuildContext context, {
    Color? textColor,
  }) {
    textColor ??= AppColors.textPrimary;

    return KoshvioTextTheme(
      bodyMiniSubTitle: Theme.of(context).textTheme.labelMedium?.copyWith(
        fontSize: AppFontSizes.bodyMiniSubTitle,
        color: textColor,
      ),
      bodySubTitle: Theme.of(context).textTheme.titleSmall?.copyWith(
        fontSize: AppFontSizes.bodySubTitle,
        color: textColor,
      ),
      bodyTextSmall: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontSize: AppFontSizes.bodyTextSmall,
        color: textColor,
      ),
      bodyTextMedium: Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontSize: AppFontSizes.bodyTextMedium,
        color: textColor,
      ),
      bodyTextLarge: Theme.of(context).textTheme.bodyLarge?.copyWith(
        fontSize: AppFontSizes.bodyTextLarge,
        color: textColor,
      ),
      headingSubTitle: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontSize: AppFontSizes.headingSubTitle,
        color: textColor,
      ),
      headingSmall: Theme.of(context).textTheme.headlineSmall?.copyWith(
        fontSize: AppFontSizes.headingSmall,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      headingXSmall: Theme.of(context).textTheme.headlineSmall?.copyWith(
        fontSize: AppFontSizes.headingXSmall,
        color: textColor,
      ),
      headingMedium: Theme.of(context).textTheme.headlineMedium?.copyWith(
        fontSize: AppFontSizes.headingMedium,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      headingLarge: Theme.of(context).textTheme.headlineLarge?.copyWith(
        fontSize: AppFontSizes.headingLarge,
        fontWeight: FontWeight.w700,
        color: textColor,
      ),
    );
  }
}
