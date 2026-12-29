import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/features/prayer/prayer_repository.dart';
import 'habit_streak.dart';
import 'habit_streak_repository.dart';
import 'streak_service.dart';

export 'habit_streak.dart';

/// Exposes ONLY the two focused Sohba streaks across the UI:
/// 1) **سلسلة الصلوات الخمس** ([allFiveStreak])
/// 2) **سلسلة صلاة الفجر** ([fajrStreak])
///
/// Retains silent offline badge-evaluation fallback keys in [badgeFallbackMap]
/// without exposing the old 8 granular habit streaks in the UI.
class HabitStreakProvider extends ChangeNotifier {
  HabitStreakProvider([PrayerRepository? prayerRepo])
      : _prayerRepo = prayerRepo ?? PrayerRepository();

  final PrayerRepository _prayerRepo;

  HabitStreak _allFive = const HabitStreak(
    habitKey: HabitStreak.allFiveKey,
    currentStreak: 0,
    longestStreak: 0,
  );
  HabitStreak _fajr = const HabitStreak(
    habitKey: HabitStreak.fajrKey,
    currentStreak: 0,
    longestStreak: 0,
  );
  Map<String, int> _badgeFallbackMap = const {};
  bool _loading = false;

  HabitStreak get allFiveStreak => _allFive;
  HabitStreak get fajrStreak => _fajr;

  /// Always returns ONLY the two focused streaks in canonical order.
  List<HabitStreak> get all => [_allFive, _fajr];

  List<HabitStreak> get active =>
      all.where((s) => s.currentStreak > 0).toList();

  /// Silent fallback counters used only by [BadgeEngine] when offline.
  Map<String, int> get badgeFallbackMap => Map.unmodifiable(_badgeFallbackMap);

  bool get loading => _loading;

  HabitStreak? byKey(String key) {
    if (key == HabitStreak.allFiveKey) return _allFive;
    if (key == HabitStreak.fajrKey) return _fajr;
    return null;
  }

  SupabaseClient? _resolveClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> loadForUser(String userId) async {
    _loading = true;
    notifyListeners();
    try {
      final now = DateTime.now();
      final logs = await _prayerRepo.fetchLogsInRangeRemoteFirst(
        userId: userId,
        from: now.subtract(const Duration(days: 120)),
        to: now,
      );

      final allFive = StreakService.computeAllFiveStreak(logs, now: now);
      final fajr = StreakService.computeFajrStreak(logs, now: now);

      var allFiveCurrent = allFive.current;
      var allFiveLongest = math.max(_allFive.longestStreak, allFive.longest);
      var fajrCurrent = fajr.current;
      var fajrLongest = math.max(_fajr.longestStreak, fajr.longest);

      final client = _resolveClient();
      if (client != null) {
        // Merge server-computed streaks if migration 028 RPC is available.
        try {
          final res = await client
              .rpc('recompute_streak', params: {'p_user_id': userId})
              .timeout(const Duration(seconds: 6));
          if (res is Map) {
            final map = Map<String, dynamic>.from(res);
            if (map.containsKey('all_five_streak')) {
              allFiveCurrent = (map['all_five_streak'] as num?)?.toInt() ??
                  allFiveCurrent;
              allFiveLongest = math.max(
                allFiveLongest,
                (map['all_five_longest'] as num?)?.toInt() ?? 0,
              );
              fajrCurrent =
                  (map['fajr_streak'] as num?)?.toInt() ?? fajrCurrent;
              fajrLongest = math.max(
                fajrLongest,
                (map['fajr_longest'] as num?)?.toInt() ?? 0,
              );
            } else {
              allFiveLongest = math.max(
                allFiveLongest,
                (map['longest'] as num?)?.toInt() ?? 0,
              );
            }
          }
        } catch (_) {}

        // Silently load legacy habit rows ONLY for offline badge fallback.
        try {
          final repo = HabitStreakRepository(client);
          final legacy = await repo.getForUser(userId);
          _badgeFallbackMap = {
            for (final h in legacy) h.habitKey: h.currentStreak,
          };
        } catch (_) {}
      }

      _allFive = HabitStreak(
        habitKey: HabitStreak.allFiveKey,
        currentStreak: allFiveCurrent,
        longestStreak: math.max(allFiveLongest, allFiveCurrent),
        lastActiveDate: allFive.lastActiveDate,
      );
      _fajr = HabitStreak(
        habitKey: HabitStreak.fajrKey,
        currentStreak: fajrCurrent,
        longestStreak: math.max(fajrLongest, fajrCurrent),
        lastActiveDate: fajr.lastActiveDate,
      );
    } catch (e) {
      debugPrint('HabitStreakProvider.loadForUser: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void clear() {
    _allFive = const HabitStreak(
      habitKey: HabitStreak.allFiveKey,
      currentStreak: 0,
      longestStreak: 0,
    );
    _fajr = const HabitStreak(
      habitKey: HabitStreak.fajrKey,
      currentStreak: 0,
      longestStreak: 0,
    );
    _badgeFallbackMap = const {};
    notifyListeners();
  }
}
