import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_text.dart';
import 'sohba_palette.dart';

export 'app_text.dart';
export 'sohba_palette.dart';

/// Unified theme factory for Sohba with first-class Dark & Light modes.
class AppTheme {
  AppTheme._();

  /// Dark Mode — "Deep Emerald Night & Warm Gold".
  static ThemeData get dark => _build(SohbaPalette.dark);

  /// Light Mode — "Warm Ivory & Royal Emerald".
  static ThemeData get light => _build(SohbaPalette.light);

  static ThemeData _build(SohbaPalette p) {
    final isDark = p.isDark;
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final fontFamily = GoogleFonts.tajawal().fontFamily;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.emerald,
      onPrimary: p.textOnAccent,
      primaryContainer: isDark ? const Color(0xFF134532) : const Color(0xFFD9EFE3),
      onPrimaryContainer: isDark ? p.mint : const Color(0xFF0A3B23),
      secondary: p.gold,
      onSecondary: p.textOnAccent,
      secondaryContainer: p.goldSoft,
      onSecondaryContainer: p.goldBright,
      tertiary: p.iman,
      onTertiary: p.textOnAccent,
      error: p.error,
      onError: p.textOnAccent,
      surface: p.surface,
      onSurface: p.textPrimary,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.surfaceMuted,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surfaceElevated,
      surfaceContainerHighest: p.surfaceElevated,
      onSurfaceVariant: p.textSecondary,
      outline: p.border,
      outlineVariant: p.border.withValues(alpha: 0.6),
      shadow: p.cardShadow,
      scrim: Colors.black,
      inverseSurface: isDark ? SohbaPalette.light.surface : SohbaPalette.dark.surface,
      onInverseSurface:
          isDark ? SohbaPalette.light.textPrimary : SohbaPalette.dark.textPrimary,
      inversePrimary: isDark ? SohbaPalette.light.emerald : SohbaPalette.dark.emerald,
    );

    final textTheme = TextTheme(
      headlineLarge: AppText.heading.copyWith(fontSize: 30, color: p.textPrimary),
      headlineMedium: AppText.heading.copyWith(color: p.textPrimary),
      headlineSmall: AppText.section.copyWith(fontSize: 22, color: p.textPrimary),
      titleLarge: AppText.section.copyWith(fontSize: 20, color: p.textPrimary),
      titleMedium: AppText.section.copyWith(color: p.textPrimary),
      titleSmall: AppText.subtitle.copyWith(fontSize: 15, color: p.textPrimary),
      bodyLarge: AppText.body.copyWith(fontSize: 16, color: p.textPrimary),
      bodyMedium: AppText.body.copyWith(color: p.textPrimary),
      bodySmall: AppText.caption.copyWith(color: p.textSecondary),
      labelLarge: AppText.button.copyWith(color: p.textPrimary),
      labelMedium: AppText.caption.copyWith(color: p.textSecondary),
      labelSmall: AppText.label.copyWith(color: p.textSecondary),
    );

    final overlayStyle = isDark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: p.background,
            systemNavigationBarIconBrightness: Brightness.light,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: p.surface,
            systemNavigationBarIconBrightness: Brightness.dark,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      extensions: [p],
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: IconThemeData(color: p.textPrimary),
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: overlayStyle,
        iconTheme: IconThemeData(color: p.textPrimary),
        actionsIconTheme: IconThemeData(color: p.textPrimary),
        titleTextStyle: AppText.section.copyWith(color: p.textPrimary),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: isDark ? p.gold : p.emerald,
        indicatorSize: TabBarIndicatorSize.label,
        labelColor: isDark ? p.goldBright : p.emerald,
        unselectedLabelColor: p.textSecondary,
        dividerColor: p.border,
        labelStyle: AppText.subtitle.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: AppText.body.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? p.background : p.surface,
        indicatorColor: (isDark ? p.gold : p.emerald).withValues(alpha: 0.16),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => AppText.caption.copyWith(
            color: s.contains(WidgetState.selected)
                ? (isDark ? p.goldBright : p.emerald)
                : p.textSecondary,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? (isDark ? p.goldBright : p.emerald)
                : p.textSecondary,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.sheetSurface,
        contentTextStyle: AppText.body.copyWith(color: p.textPrimary),
        actionTextColor: p.goldBright,
        behavior: SnackBarBehavior.floating,
        elevation: isDark ? 4 : 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? p.surfaceElevated : p.surfaceElevated,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        labelStyle: AppText.body.copyWith(color: p.textSecondary, fontSize: 14),
        floatingLabelStyle: AppText.caption.copyWith(
          color: p.emerald,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: AppText.body.copyWith(
          color: p.textSecondary.withValues(alpha: 0.72),
          fontSize: 14,
        ),
        prefixIconColor: p.textSecondary,
        suffixIconColor: p.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.emerald, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.error.withValues(alpha: 0.85)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.error, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.sheetSurface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 8 : 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: p.border),
        ),
        titleTextStyle: AppText.section.copyWith(
          fontSize: 19,
          color: p.textPrimary,
        ),
        contentTextStyle: AppText.body.copyWith(
          fontSize: 14,
          color: p.textSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.sheetSurface,
        modalBackgroundColor: p.sheetSurface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 8 : 12,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return p.textSecondary.withValues(alpha: 0.4);
          }
          if (states.contains(WidgetState.selected)) {
            return isDark ? p.goldBright : Colors.white;
          }
          return isDark ? p.textSecondary : p.surface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return p.border.withValues(alpha: 0.4);
          }
          if (states.contains(WidgetState.selected)) {
            return isDark ? p.emerald : p.emerald;
          }
          return isDark ? p.surfaceMuted : p.border;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return p.border;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.emerald;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(p.textOnAccent),
        side: BorderSide(color: p.border, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.emerald,
        inactiveTrackColor: p.progressTrack,
        thumbColor: isDark ? p.goldBright : p.emerald,
        overlayColor: p.emerald.withValues(alpha: 0.18),
        valueIndicatorColor: p.emerald,
        valueIndicatorTextStyle: AppText.caption.copyWith(color: p.textOnAccent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: isDark ? p.mint : p.emerald,
        linearTrackColor: p.progressTrack,
        circularTrackColor: p.progressTrack,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
        textColor: p.textPrimary,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? p.mint : p.emerald,
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.emerald,
          foregroundColor: p.textOnAccent,
          textStyle: AppText.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.emerald,
          foregroundColor: p.textOnAccent,
          elevation: 0,
          textStyle: AppText.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: isDark ? p.mint : p.emerald,
          side: BorderSide(color: p.emerald.withValues(alpha: 0.5)),
          textStyle: AppText.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.sheetSurface),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.sheetSurface,
        surfaceTintColor: Colors.transparent,
        textStyle: AppText.body.copyWith(color: p.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.sheetSurface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: p.emerald,
        headerForegroundColor: p.textOnAccent,
        rangeSelectionBackgroundColor: p.emerald.withValues(alpha: 0.18),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.sheetSurface,
        dialBackgroundColor: p.surfaceMuted,
        hourMinuteColor: p.surfaceElevated,
        hourMinuteTextColor: p.textPrimary,
      ),
    );
  }
}
