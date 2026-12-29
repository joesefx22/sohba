import 'package:flutter/material.dart';

import 'sohba_palette.dart';

export 'sohba_palette.dart';

/// Static fallback tokens aligned with Sohba's Dark Mode
/// ("Deep Emerald Night & Warm Gold").
///
/// Prefer `context.sohba` (from [SohbaPalette]) in all widgets so screens
/// adapt seamlessly to both Light Mode and Dark Mode.
class AppColors {
  AppColors._();

  // Backgrounds
  static const background = Color(0xFF071612);
  static const backgroundSecondary = Color(0xFF0B201B);
  static const surface = Color(0xFF0F2620);
  static const surfaceElevated = Color(0xFF15332B);

  // Brand accents
  static const emerald = Color(0xFF1E9B6B);
  static const mint = Color(0xFF4ADE9E);
  static const gold = Color(0xFFD8B65A);
  static const goldBright = Color(0xFFF2D785);
  static const iman = Color(0xFFA794EE);

  // Feedback
  static const success = Color(0xFF4ADE9E);
  static const error = Color(0xFFD96B6B);
  static const warning = Color(0xFFE8B454);
  static const streak = Color(0xFFFF9B50);

  // Text
  static const text = Color(0xFFF4F7F5);
  static const textSecondary = Color(0xFF99AFA7);

  // Rarity
  static const rarityCommon = Color(0xFF99AFA7);
  static const rarityRare = Color(0xFF74A7F7);
  static const rarityEpic = Color(0xFFA794EE);
  static const rarityLegendary = gold;

  // Gradients
  static final progressGradient = SohbaPalette.dark.primaryGradient;
  static final goldGradient = SohbaPalette.dark.goldGradient;
  static final backgroundLinearGradient = SohbaPalette.dark.backgroundGradient;

  static Color getRarityColor(String rarity) =>
      SohbaPalette.dark.rarityColor(rarity);
}
