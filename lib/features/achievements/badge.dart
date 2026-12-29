import 'package:flutter/material.dart';

import 'package:sohba/core/theme/sohba_palette.dart';

enum BadgeTier { bronze, silver, gold, platinum }

enum BadgeCategory { prayer, streak, athkar, special }

extension BadgeTierX on BadgeTier {
  Color themedColor(SohbaPalette p) {
    switch (this) {
      case BadgeTier.bronze:
        return p.isDark ? const Color(0xFFC98749) : const Color(0xFFA86425);
      case BadgeTier.silver:
        return p.isDark ? const Color(0xFFC4CFD4) : const Color(0xFF6B7D78);
      case BadgeTier.gold:
        return p.gold;
      case BadgeTier.platinum:
        return p.isDark ? p.mint : p.congregation;
    }
  }

  /// Metallic multi-stop gradient for [IslamicMedalWidget].
  List<Color> medalGradient(SohbaPalette p) {
    switch (this) {
      case BadgeTier.bronze:
        return p.isDark
            ? const [Color(0xFFE4A76A), Color(0xFFC98749), Color(0xFF8C5320)]
            : const [Color(0xFFD99552), Color(0xFFB36B2A), Color(0xFF7D4718)];
      case BadgeTier.silver:
        return p.isDark
            ? const [Color(0xFFE5EDF0), Color(0xFFB9C6CC), Color(0xFF7F9099)]
            : const [Color(0xFFC7D3D8), Color(0xFF93A6AE), Color(0xFF62757C)];
      case BadgeTier.gold:
        return p.isDark
            ? [p.goldBright, p.gold, const Color(0xFF9A7223)]
            : [const Color(0xFFE5BC5C), p.gold, p.goldBright];
      case BadgeTier.platinum:
        return p.isDark
            ? [const Color(0xFF9BF4CC), p.mint, p.emerald]
            : [const Color(0xFF56C9A7), p.congregation, p.emerald];
    }
  }

  int get sortOrder {
    switch (this) {
      case BadgeTier.bronze:
        return 0;
      case BadgeTier.silver:
        return 1;
      case BadgeTier.gold:
        return 2;
      case BadgeTier.platinum:
        return 3;
    }
  }

  Color get color => themedColor(SohbaPalette.dark);

  String get labelAr {
    switch (this) {
      case BadgeTier.bronze:
        return 'برونزي';
      case BadgeTier.silver:
        return 'فضي';
      case BadgeTier.gold:
        return 'ذهبي';
      case BadgeTier.platinum:
        return 'بلاتيني';
    }
  }
}

extension BadgeCategoryX on BadgeCategory {
  String get labelAr {
    switch (this) {
      case BadgeCategory.prayer:
        return 'الصلاة';
      case BadgeCategory.streak:
        return 'المواصلة';
      case BadgeCategory.athkar:
        return 'القيام والأذكار';
      case BadgeCategory.special:
        return 'خاصة';
    }
  }

  IconData get icon {
    switch (this) {
      case BadgeCategory.prayer:
        return Icons.mosque_rounded;
      case BadgeCategory.streak:
        return Icons.local_fire_department_rounded;
      case BadgeCategory.athkar:
        return Icons.nights_stay_rounded;
      case BadgeCategory.special:
        return Icons.auto_awesome_rounded;
    }
  }
}

/// Authentic Quran or Hadith reference linked to a badge via `sources`.
@immutable
class BadgeSource {
  const BadgeSource({
    required this.id,
    required this.textAr,
    required this.reference,
    this.grade,
    this.url,
  });

  final String id;
  final String textAr;
  final String reference;
  final String? grade;
  final String? url;

  factory BadgeSource.fromJson(Map<String, dynamic> json) => BadgeSource(
        id: json['id'] as String? ?? '',
        textAr: json['text_ar'] as String? ?? '',
        reference: json['reference'] as String? ?? '',
        grade: json['grade'] as String?,
        url: json['url'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'text_ar': textAr,
        'reference': reference,
        if (grade != null) 'grade': grade,
        if (url != null) 'url': url,
      };
}

class Badge {
  final String id;
  final String nameAr;
  final String description;
  final String icon;
  final BadgeTier tier;
  final BadgeCategory category;
  final String condition;
  final int? targetValue;
  final Map<String, dynamic>? requirements;
  final int rewardXp;
  final int rewardHasanat;
  final bool isSecret;
  final String? sourceId;
  final BadgeSource? source;

  const Badge({
    required this.id,
    required this.nameAr,
    required this.description,
    required this.icon,
    required this.tier,
    required this.category,
    required this.condition,
    this.targetValue,
    this.requirements,
    this.rewardXp = 0,
    this.rewardHasanat = 0,
    this.isSecret = false,
    this.sourceId,
    this.source,
  });

  bool get isCompound => condition == 'compound' && requirements != null;

  IconData get iconData {
    const map = {
      'wb_twilight': Icons.wb_twilight,
      'mosque': Icons.mosque,
      'nightlight': Icons.nightlight,
      'book': Icons.menu_book,
      'local_fire_department': Icons.local_fire_department,
      'crown': Icons.workspace_premium,
      'workspace_premium': Icons.workspace_premium,
      'star': Icons.star,
      'sparkle': Icons.auto_awesome,
      'wb_sunny': Icons.wb_sunny,
      'groups': Icons.groups,
      'trophy': Icons.emoji_events,
    };
    return map[icon] ?? Icons.emoji_events;
  }

  factory Badge.fromJson(Map<String, dynamic> json) {
    final rawSource = json['source'];
    BadgeSource? parsedSource;
    if (rawSource is Map) {
      final map = Map<String, dynamic>.from(rawSource);
      if ((map['text_ar'] as String?)?.isNotEmpty == true) {
        parsedSource = BadgeSource.fromJson(map);
      }
    }

    final rawTier = json['tier'] as String? ?? 'bronze';
    final rawCategory = json['category'] as String? ?? 'prayer';

    return Badge(
      id: json['id'] as String,
      nameAr: json['name_ar'] as String,
      description: json['description'] as String,
      icon: json['icon'] as String? ?? 'trophy',
      tier: BadgeTier.values.firstWhere(
        (t) => t.name == rawTier,
        orElse: () => BadgeTier.bronze,
      ),
      category: BadgeCategory.values.firstWhere(
        (c) => c.name == rawCategory,
        orElse: () => BadgeCategory.prayer,
      ),
      condition: json['condition'] as String,
      targetValue: (json['target_value'] as num?)?.toInt(),
      requirements: json['requirements'] != null
          ? Map<String, dynamic>.from(json['requirements'] as Map)
          : null,
      rewardXp: (json['reward_xp'] as num?)?.toInt() ?? 0,
      rewardHasanat: (json['reward_hasanat'] as num?)?.toInt() ?? 0,
      isSecret: json['is_secret'] == true,
      sourceId: json['source_id'] as String?,
      source: parsedSource,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name_ar': nameAr,
        'description': description,
        'icon': icon,
        'tier': tier.name,
        'category': category.name,
        'condition': condition,
        'target_value': targetValue,
        if (requirements != null) 'requirements': requirements,
        'reward_xp': rewardXp,
        'reward_hasanat': rewardHasanat,
        'is_secret': isSecret,
        if (sourceId != null) 'source_id': sourceId,
        if (source != null) 'source': source!.toJson(),
      };

  @override
  String toString() =>
      'Badge($id, tier: ${tier.name}, condition: $condition, '
      'compound: $isCompound)';
}

class UserBadge {
  final String badgeId;
  final DateTime unlockedAt;

  const UserBadge({required this.badgeId, required this.unlockedAt});

  factory UserBadge.fromJson(Map<String, dynamic> json) {
    return UserBadge(
      badgeId: json['badge_id'] as String,
      unlockedAt: DateTime.parse(json['unlocked_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'badge_id': badgeId,
        'unlocked_at': unlockedAt.toIso8601String(),
      };
}

/// Live progress of a single sub-requirement inside a compound mission badge.
@immutable
class MissionRequirementProgress {
  const MissionRequirementProgress({
    required this.key,
    required this.labelAr,
    required this.current,
    required this.target,
    required this.completed,
  });

  final String key;
  final String labelAr;
  final int current;
  final int target;
  final bool completed;

  double get ratio => target <= 0
      ? (completed ? 1.0 : 0.0)
      : (current / target).clamp(0.0, 1.0);
}

/// Unified real-time progress snapshot for any simple or compound [Badge].
@immutable
class BadgeProgress {
  const BadgeProgress({
    required this.current,
    required this.target,
    required this.ratio,
    required this.progressLabel,
    this.requirements = const [],
  });

  final int current;
  final int target;
  final double ratio;
  final String progressLabel;
  final List<MissionRequirementProgress> requirements;

  bool get isMet => target > 0 ? current >= target : ratio >= 1.0;
  bool get hasSubRequirements => requirements.isNotEmpty;
}

/// Server-aligned context used by [BadgeEngine] to compute progress and
/// evaluate unlock eligibility for both simple and compound badges.
@immutable
class BadgeContext {
  // Streaks & cumulative metrics
  final int fajrCongregationStreak;
  final int allPrayersOnTimeDays;
  final int qiyamStreak;
  final int athkarStreak;
  final int overallStreak;
  final int longestStreak;
  final int totalHasanat;

  // Rolling 7-day / 30-day windows
  final int weeklyPrayersCount;
  final int fajrMosqueDays;
  final int weeklyJamaahCount;
  final int weeklyMosqueCount;
  final int weeklyHasanat;
  final int monthlyJamaahCount;

  // Compound / Qiyam / Sunnah / Duha metrics (last 7 days)
  final int bestDailySunnahRakat;
  final bool hasDuhaRecent;
  final int duhaDaysWeek;

  /// Map of `YYYY-MM-DD` -> list of daily fact keys
  /// (e.g. `fajr_mosque`, `fajr_congregation`, `isha_congregation`,
  /// `witr`, `shaf`, `duha`, `qiyam`, `dua`).
  final Map<String, List<String>> recentDayFacts;
  final DateTime? computedAt;

  const BadgeContext({
    this.fajrCongregationStreak = 0,
    this.allPrayersOnTimeDays = 0,
    this.qiyamStreak = 0,
    this.athkarStreak = 0,
    this.overallStreak = 0,
    this.longestStreak = 0,
    this.totalHasanat = 0,
    this.weeklyPrayersCount = 0,
    this.fajrMosqueDays = 0,
    this.weeklyJamaahCount = 0,
    this.weeklyMosqueCount = 0,
    this.weeklyHasanat = 0,
    this.monthlyJamaahCount = 0,
    this.bestDailySunnahRakat = 0,
    this.hasDuhaRecent = false,
    this.duhaDaysWeek = 0,
    this.recentDayFacts = const {},
    this.computedAt,
  });

  int valueFor(String condition) {
    switch (condition) {
      case 'fajr_congregation_streak':
        return fajrCongregationStreak;
      case 'all_prayers_on_time':
        return allPrayersOnTimeDays;
      case 'qiyam_streak':
        return qiyamStreak;
      case 'athkar_streak':
        return athkarStreak;
      case 'overall_streak':
        return overallStreak;
      case 'longest_streak':
        return longestStreak;
      case 'total_hasanat':
        return totalHasanat;
      case 'weekly_prayers_count':
        return weeklyPrayersCount;
      case 'fajr_mosque_days':
        return fajrMosqueDays;
      case 'weekly_jamaah_count':
        return weeklyJamaahCount;
      case 'weekly_mosque_count':
        return weeklyMosqueCount;
      case 'weekly_hasanat':
        return weeklyHasanat;
      case 'monthly_jamaah_count':
        return monthlyJamaahCount;
      case 'best_daily_sunnah_rakat':
      case 'min_sunnah_rakat':
        return bestDailySunnahRakat;
      case 'duha_days_week':
        return duhaDaysWeek;
      case 'has_duha':
        return hasDuhaRecent ? 1 : 0;
      default:
        return 0;
    }
  }

  factory BadgeContext.fromJson(Map<String, dynamic> json) {
    final rawFacts = json['recent_day_facts'];
    final parsedFacts = <String, List<String>>{};
    if (rawFacts is Map) {
      for (final entry in rawFacts.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (value is List) {
          parsedFacts[key] = value.map((e) => e.toString()).toList();
        }
      }
    }

    int asInt(String key) => (json[key] as num?)?.toInt() ?? 0;

    return BadgeContext(
      fajrCongregationStreak: asInt('fajr_congregation_streak'),
      allPrayersOnTimeDays: asInt('all_prayers_on_time'),
      qiyamStreak: asInt('qiyam_streak'),
      athkarStreak: asInt('athkar_streak'),
      overallStreak: asInt('overall_streak'),
      longestStreak: asInt('longest_streak'),
      totalHasanat: asInt('total_hasanat'),
      weeklyPrayersCount: asInt('weekly_prayers_count'),
      fajrMosqueDays: asInt('fajr_mosque_days'),
      weeklyJamaahCount: asInt('weekly_jamaah_count'),
      weeklyMosqueCount: asInt('weekly_mosque_count'),
      weeklyHasanat: asInt('weekly_hasanat'),
      monthlyJamaahCount: asInt('monthly_jamaah_count'),
      bestDailySunnahRakat: asInt('best_daily_sunnah_rakat'),
      hasDuhaRecent: json['has_duha_recent'] == true,
      duhaDaysWeek: asInt('duha_days_week'),
      recentDayFacts: parsedFacts,
      computedAt: json['computed_at'] != null
          ? DateTime.tryParse(json['computed_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'fajr_congregation_streak': fajrCongregationStreak,
        'all_prayers_on_time': allPrayersOnTimeDays,
        'qiyam_streak': qiyamStreak,
        'athkar_streak': athkarStreak,
        'overall_streak': overallStreak,
        'longest_streak': longestStreak,
        'total_hasanat': totalHasanat,
        'weekly_prayers_count': weeklyPrayersCount,
        'fajr_mosque_days': fajrMosqueDays,
        'weekly_jamaah_count': weeklyJamaahCount,
        'weekly_mosque_count': weeklyMosqueCount,
        'weekly_hasanat': weeklyHasanat,
        'monthly_jamaah_count': monthlyJamaahCount,
        'best_daily_sunnah_rakat': bestDailySunnahRakat,
        'has_duha_recent': hasDuhaRecent,
        'duha_days_week': duhaDaysWeek,
        'recent_day_facts': recentDayFacts,
        if (computedAt != null) 'computed_at': computedAt!.toIso8601String(),
      };
}
