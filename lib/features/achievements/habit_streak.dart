class HabitStreak {
  static const String allFiveKey = 'all_five_prayers';
  static const String fajrKey = 'fajr_prayer';

  final String habitKey;
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastActiveDate;

  const HabitStreak({
    required this.habitKey,
    required this.currentStreak,
    required this.longestStreak,
    this.lastActiveDate,
  });

  String get labelAr {
    switch (habitKey) {
      case allFiveKey:
        return 'سلسلة الصلوات الخمس';
      case fajrKey:
        return 'سلسلة صلاة الفجر';
      default:
        return habitKey;
    }
  }

  String get subtitleAr {
    switch (habitKey) {
      case allFiveKey:
        return 'الالتزام بالصلوات الخمس يوميًا في وقتها';
      case fajrKey:
        return 'أداء صلاة الفجر في وقتها يوميًا';
      default:
        return '';
    }
  }

  factory HabitStreak.fromJson(Map<String, dynamic> j) => HabitStreak(
        habitKey: j['habit_key'] as String,
        currentStreak: (j['current_streak'] as num?)?.toInt() ?? 0,
        longestStreak: (j['longest_streak'] as num?)?.toInt() ?? 0,
        lastActiveDate: j['last_active_date'] != null
            ? DateTime.parse(j['last_active_date'] as String)
            : null,
      );
}
