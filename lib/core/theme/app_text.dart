import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Sohba — Typography scale (SINGLE SOURCE OF TRUTH).
///
/// Styles intentionally omit hardcoded text colors so they inherit the active
/// Light/Dark theme foreground automatically. Override with `context.sohba`
/// semantic colors (e.g. `AppText.caption.copyWith(color: p.textSecondary)`)
/// when secondary or accented text is needed.
class AppText {
  AppText._();

  /// Arabic font — loaded via google_fonts (no asset needed).
  static TextStyle _f(TextStyle s) => GoogleFonts.tajawal(textStyle: s);

  static const _tabular = [FontFeature.tabularFigures()];

  // ============================================
  // HEADINGS
  // ============================================

  /// Main page title (e.g. "الصلاة", "العبادات").
  static final TextStyle heading = _f(const TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 1.3,
  ));

  /// Section title inside a page.
  static final TextStyle section = _f(const TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.35,
  ));

  /// Sub-section title (inside cards).
  static final TextStyle subtitle = _f(const TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.4,
  ));

  // ============================================
  // BODY
  // ============================================

  /// Primary body text.
  static final TextStyle body = _f(const TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
  ));

  /// Secondary / caption text.
  static final TextStyle caption = _f(const TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.4,
  ));

  /// Very small labels (badges, chips).
  static final TextStyle label = _f(const TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.3,
  ));

  // ============================================
  // NUMBERS / STATS
  // ============================================

  /// Large number (e.g. Hasanat / Himmah hero balance).
  static final TextStyle numberLarge = _f(const TextStyle(
    fontSize: 46,
    fontWeight: FontWeight.w800,
    height: 1.1,
    fontFeatures: _tabular,
  ));

  /// Medium number.
  static final TextStyle numberMedium = _f(const TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.2,
    fontFeatures: _tabular,
  ));

  /// Small number (small stat cards).
  static final TextStyle numberSmall = _f(const TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    fontFeatures: _tabular,
  ));

  /// Hero number — aliases `numberLarge` for backward compatibility.
  static TextStyle get number => numberLarge;

  // ============================================
  // SPECIAL
  // ============================================

  /// Invite code / keys (wide letter spacing).
  static final TextStyle code = _f(const TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: 6,
    height: 1.2,
  ));

  /// Primary button label.
  static final TextStyle button = _f(const TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.2,
  ));
}
