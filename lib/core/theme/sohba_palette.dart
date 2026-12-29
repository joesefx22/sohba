import 'package:flutter/material.dart';

/// Semantic color tokens for Sohba's unified Design System.
///
/// Access via `context.sohba` or `SohbaPalette.of(context)`.
@immutable
class SohbaPalette extends ThemeExtension<SohbaPalette> {
  const SohbaPalette({
    required this.isDark,
    required this.background,
    required this.backgroundGradientTop,
    required this.backgroundGradientBottom,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.border,
    required this.borderAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.textOnAccent,
    required this.gold,
    required this.goldBright,
    required this.goldSoft,
    required this.emerald,
    required this.mint,
    required this.mosque,
    required this.congregation,
    required this.individual,
    required this.qada,
    required this.missed,
    required this.upcoming,
    required this.pending,
    required this.streak,
    required this.iman,
    required this.warning,
    required this.error,
    required this.success,
    required this.prayerFajr,
    required this.prayerDhuhr,
    required this.prayerAsr,
    required this.prayerMaghrib,
    required this.prayerIsha,
  });

  final bool isDark;

  // Backgrounds
  final Color background;
  final Color backgroundGradientTop;
  final Color backgroundGradientBottom;

  // Surfaces
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceMuted;

  // Borders
  final Color border;
  final Color borderAccent;

  // Typography
  final Color textPrimary;
  final Color textSecondary;
  final Color textOnAccent;

  // Gold accents
  final Color gold;
  final Color goldBright;
  final Color goldSoft;

  // Brand & Prayer Status
  final Color emerald;
  final Color mint;
  final Color mosque;
  final Color congregation;
  final Color individual;
  final Color qada;
  final Color missed;
  final Color upcoming;
  final Color pending;

  // Semantic feedback
  final Color streak;
  final Color iman;
  final Color warning;
  final Color error;
  final Color success;

  // Five daily prayer accents
  final Color prayerFajr;
  final Color prayerDhuhr;
  final Color prayerAsr;
  final Color prayerMaghrib;
  final Color prayerIsha;

  /// Dark Mode — "Deep Emerald Night & Warm Gold".
  static const dark = SohbaPalette(
    isDark: true,
    background: Color(0xFF071612),
    backgroundGradientTop: Color(0xFF061310),
    backgroundGradientBottom: Color(0xFF0B201B),
    surface: Color(0xFF0F2620),
    surfaceElevated: Color(0xFF15332B),
    surfaceMuted: Color(0xFF0C1E19),
    border: Color(0xFF1E3F35),
    borderAccent: Color(0x73D8B65A),
    textPrimary: Color(0xFFF4F7F5),
    textSecondary: Color(0xFF99AFA7),
    textOnAccent: Color(0xFF061310),
    gold: Color(0xFFD8B65A),
    goldBright: Color(0xFFF2D785),
    goldSoft: Color(0xFF262317),
    emerald: Color(0xFF1E9B6B),
    mint: Color(0xFF4ADE9E),
    mosque: Color(0xFF1E9B6B),
    congregation: Color(0xFF2CB5A0),
    individual: Color(0xFFE5A93C),
    qada: Color(0xFF5FA8C9),
    missed: Color(0xFFD96B6B),
    upcoming: Color(0xFF839C93),
    pending: Color(0xFFE5A93C),
    streak: Color(0xFFFF9B50),
    iman: Color(0xFFA794EE),
    warning: Color(0xFFE8B454),
    error: Color(0xFFD96B6B),
    success: Color(0xFF4ADE9E),
    prayerFajr: Color(0xFF74A7F7),
    prayerDhuhr: Color(0xFFF2C25A),
    prayerAsr: Color(0xFFF09659),
    prayerMaghrib: Color(0xFFE67A92),
    prayerIsha: Color(0xFFA98CE8),
  );

  /// Light Mode — "Warm Ivory & Royal Emerald".
  static const light = SohbaPalette(
    isDark: false,
    background: Color(0xFFF7F8F3),
    backgroundGradientTop: Color(0xFFF7F8F3),
    backgroundGradientBottom: Color(0xFFEDF3EE),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF2F6F3),
    surfaceMuted: Color(0xFFE6EFE8),
    border: Color(0xFFDFE7E1),
    borderAccent: Color(0x66B5852A),
    textPrimary: Color(0xFF142B22),
    textSecondary: Color(0xFF5C7067),
    textOnAccent: Color(0xFFFFFFFF),
    gold: Color(0xFFB5852A),
    goldBright: Color(0xFF8F6517),
    goldSoft: Color(0xFFFBF3DC),
    emerald: Color(0xFF146C43),
    mint: Color(0xFF1B8A5A),
    mosque: Color(0xFF146C43),
    congregation: Color(0xFF1B8F7E),
    individual: Color(0xFFC98412),
    qada: Color(0xFF3A7B99),
    missed: Color(0xFFC24D5E),
    upcoming: Color(0xFF7C8F86),
    pending: Color(0xFFC98412),
    streak: Color(0xFFD96B1F),
    iman: Color(0xFF6B52B8),
    warning: Color(0xFFC47F17),
    error: Color(0xFFC24D5E),
    success: Color(0xFF146C43),
    prayerFajr: Color(0xFF3E72CC),
    prayerDhuhr: Color(0xFFC98A16),
    prayerAsr: Color(0xFFD06A28),
    prayerMaghrib: Color(0xFFC44966),
    prayerIsha: Color(0xFF6D4DB8),
  );

  /// Retrieve the active [SohbaPalette] from [BuildContext].
  /// Falls back safely based on Theme brightness if extension is absent.
  static SohbaPalette of(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<SohbaPalette>();
    if (ext != null) return ext;
    return theme.brightness == Brightness.dark ? dark : light;
  }

  /// Background gradient spanning top to bottom of the scaffold.
  LinearGradient get backgroundGradient => LinearGradient(
        colors: [backgroundGradientTop, background, backgroundGradientBottom],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  /// Primary emerald brand gradient for hero headers & primary actions.
  LinearGradient get primaryGradient => isDark
      ? const LinearGradient(
          colors: [Color(0xFF178057), Color(0xFF28B57E)],
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
        )
      : const LinearGradient(
          colors: [Color(0xFF146C43), Color(0xFF1E9B6B)],
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
        );

  /// Warm gold gradient for featured honors, avatars, and gold CTA buttons.
  LinearGradient get goldGradient => isDark
      ? const LinearGradient(
          colors: [Color(0xFFB78E38), Color(0xFFF2D785), Color(0xFFD8B65A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFF9A6E1C), Color(0xFFC79535), Color(0xFFB5852A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

  /// Deep emerald header gradient (always dark emerald with white/gold foreground).
  LinearGradient get heroHeaderGradient => isDark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF103E2E), Color(0xFF185B43)],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF146C43), Color(0xFF1E9B6B)],
        );

  /// Subtle track color for linear progress bars.
  Color get progressTrack =>
      isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFDCE5DF);

  /// Subtle overlay tint for unselected chips and recessed containers.
  Color get subtleFill => isDark
      ? Colors.white.withValues(alpha: 0.06)
      : const Color(0xFF142B22).withValues(alpha: 0.04);

  /// Ambient shadow color for cards and nav bars.
  Color get cardShadow =>
      isDark ? const Color(0x66020A08) : const Color(0x14142B22);

  /// Modal / bottom sheet surface color.
  Color get sheetSurface => isDark ? surfaceElevated : surface;

  /// Rank medal color for leaderboards (1st, 2nd, 3rd, others).
  Color rankColor(int rank) {
    switch (rank) {
      case 1:
        return isDark ? const Color(0xFFF2C94C) : const Color(0xFFC79112);
      case 2:
        return isDark ? const Color(0xFFBFC8CE) : const Color(0xFF7B8B94);
      case 3:
        return isDark ? const Color(0xFFD58F53) : const Color(0xFFB06A32);
      default:
        return textSecondary;
    }
  }

  /// Rarity color helper.
  Color rarityColor(String rarity) {
    switch (rarity.toLowerCase()) {
      case 'legendary':
        return gold;
      case 'epic':
        return iman;
      case 'rare':
        return prayerFajr;
      default:
        return textSecondary;
    }
  }

  @override
  SohbaPalette copyWith({
    bool? isDark,
    Color? background,
    Color? backgroundGradientTop,
    Color? backgroundGradientBottom,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceMuted,
    Color? border,
    Color? borderAccent,
    Color? textPrimary,
    Color? textSecondary,
    Color? textOnAccent,
    Color? gold,
    Color? goldBright,
    Color? goldSoft,
    Color? emerald,
    Color? mint,
    Color? mosque,
    Color? congregation,
    Color? individual,
    Color? qada,
    Color? missed,
    Color? upcoming,
    Color? pending,
    Color? streak,
    Color? iman,
    Color? warning,
    Color? error,
    Color? success,
    Color? prayerFajr,
    Color? prayerDhuhr,
    Color? prayerAsr,
    Color? prayerMaghrib,
    Color? prayerIsha,
  }) {
    return SohbaPalette(
      isDark: isDark ?? this.isDark,
      background: background ?? this.background,
      backgroundGradientTop:
          backgroundGradientTop ?? this.backgroundGradientTop,
      backgroundGradientBottom:
          backgroundGradientBottom ?? this.backgroundGradientBottom,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      borderAccent: borderAccent ?? this.borderAccent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textOnAccent: textOnAccent ?? this.textOnAccent,
      gold: gold ?? this.gold,
      goldBright: goldBright ?? this.goldBright,
      goldSoft: goldSoft ?? this.goldSoft,
      emerald: emerald ?? this.emerald,
      mint: mint ?? this.mint,
      mosque: mosque ?? this.mosque,
      congregation: congregation ?? this.congregation,
      individual: individual ?? this.individual,
      qada: qada ?? this.qada,
      missed: missed ?? this.missed,
      upcoming: upcoming ?? this.upcoming,
      pending: pending ?? this.pending,
      streak: streak ?? this.streak,
      iman: iman ?? this.iman,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      success: success ?? this.success,
      prayerFajr: prayerFajr ?? this.prayerFajr,
      prayerDhuhr: prayerDhuhr ?? this.prayerDhuhr,
      prayerAsr: prayerAsr ?? this.prayerAsr,
      prayerMaghrib: prayerMaghrib ?? this.prayerMaghrib,
      prayerIsha: prayerIsha ?? this.prayerIsha,
    );
  }

  @override
  SohbaPalette lerp(ThemeExtension<SohbaPalette>? other, double t) {
    if (other is! SohbaPalette) return this;
    return SohbaPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: Color.lerp(background, other.background, t)!,
      backgroundGradientTop:
          Color.lerp(backgroundGradientTop, other.backgroundGradientTop, t)!,
      backgroundGradientBottom: Color.lerp(
        backgroundGradientBottom,
        other.backgroundGradientBottom,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderAccent: Color.lerp(borderAccent, other.borderAccent, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textOnAccent: Color.lerp(textOnAccent, other.textOnAccent, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldBright: Color.lerp(goldBright, other.goldBright, t)!,
      goldSoft: Color.lerp(goldSoft, other.goldSoft, t)!,
      emerald: Color.lerp(emerald, other.emerald, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      mosque: Color.lerp(mosque, other.mosque, t)!,
      congregation: Color.lerp(congregation, other.congregation, t)!,
      individual: Color.lerp(individual, other.individual, t)!,
      qada: Color.lerp(qada, other.qada, t)!,
      missed: Color.lerp(missed, other.missed, t)!,
      upcoming: Color.lerp(upcoming, other.upcoming, t)!,
      pending: Color.lerp(pending, other.pending, t)!,
      streak: Color.lerp(streak, other.streak, t)!,
      iman: Color.lerp(iman, other.iman, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      success: Color.lerp(success, other.success, t)!,
      prayerFajr: Color.lerp(prayerFajr, other.prayerFajr, t)!,
      prayerDhuhr: Color.lerp(prayerDhuhr, other.prayerDhuhr, t)!,
      prayerAsr: Color.lerp(prayerAsr, other.prayerAsr, t)!,
      prayerMaghrib: Color.lerp(prayerMaghrib, other.prayerMaghrib, t)!,
      prayerIsha: Color.lerp(prayerIsha, other.prayerIsha, t)!,
    );
  }
}

/// Shorthand extension to access Sohba's palette from any [BuildContext].
extension SohbaThemeContext on BuildContext {
  SohbaPalette get sohba => SohbaPalette.of(this);
}
