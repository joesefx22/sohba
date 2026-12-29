import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/features/prayer/prayer_repository.dart';
import 'streak_service.dart';

class StreakMilestone {
  final int value;
  final bool justReached;
  const StreakMilestone(this.value, {this.justReached = false});
}

/// Manages Sohba's two focused streaks:
/// 1) All 5 daily prayers streak ([allFiveStreak] / [currentStreak])
/// 2) Fajr on-time streak ([fajrStreak])
class StreakProvider extends ChangeNotifier {
  StreakProvider([PrayerRepository? prayerRepo])
      : _prayerRepo = prayerRepo ?? PrayerRepository();

  final PrayerRepository _prayerRepo;

  int _allFiveStreak = 0;
  int _longestAllFiveStreak = 0;
  DateTime? _lastActiveDate;

  int _fajrStreak = 0;
  int _longestFajrStreak = 0;
  DateTime? _fajrLastActiveDate;

  bool _loading = false;

  /// Consecutive days completing all 5 daily prayers on time.
  int get allFiveStreak => _allFiveStreak;
  int get currentStreak => _allFiveStreak;
  int get longestAllFiveStreak => _longestAllFiveStreak;
  int get longestStreak => _longestAllFiveStreak;
  DateTime? get lastActiveDate => _lastActiveDate;

  /// Consecutive days praying Fajr on time (mosque / congregation / individual).
  int get fajrStreak => _fajrStreak;
  int get longestFajrStreak => _longestFajrStreak;
  DateTime? get fajrLastActiveDate => _fajrLastActiveDate;

  bool get loading => _loading;

  double get bonusMultiplier =>
      StreakService.streakBonusMultiplier(_allFiveStreak);

  int get bonusPercent => StreakService.streakBonusPercent(_allFiveStreak);

  int? get nextMilestone => StreakService.nextMilestone(_allFiveStreak);

  double get progressToNextMilestone =>
      StreakService.progressToNextMilestone(_allFiveStreak);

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
      final from = now.subtract(const Duration(days: 120));
      final logs = await _prayerRepo.fetchLogsInRangeRemoteFirst(
        userId: userId,
        from: from,
        to: now,
      );

      final allFive = StreakService.computeAllFiveStreak(logs, now: now);
      final fajr = StreakService.computeFajrStreak(logs, now: now);

      _allFiveStreak = allFive.current;
      _longestAllFiveStreak =
          math.max(_longestAllFiveStreak, allFive.longest);
      _lastActiveDate = allFive.lastActiveDate;

      _fajrStreak = fajr.current;
      _longestFajrStreak = math.max(_longestFajrStreak, fajr.longest);
      _fajrLastActiveDate = fajr.lastActiveDate;

      // Sync with server-authoritative recompute_streak when online to preserve
      // historical longest streaks beyond the 120-day window.
      final client = _resolveClient();
      if (client != null) {
        try {
          final res = await client
              .rpc('recompute_streak', params: {'p_user_id': userId})
              .timeout(const Duration(seconds: 6));
          _applyRpcResult(res);
        } catch (_) {
          // Offline or pre-028 fallback already computed accurately above.
        }
      }
    } catch (e) {
      debugPrint('StreakProvider.loadForUser: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<int?> recordActivity({required String userId}) async {
    final oldStreak = _allFiveStreak;

    final client = _resolveClient();
    var syncedFromServer = false;

    if (client != null) {
      try {
        final res = await client
            .rpc('recompute_streak', params: {'p_user_id': userId})
            .timeout(const Duration(seconds: 6));
        syncedFromServer = _applyRpcResult(res);
      } catch (e) {
        debugPrint('StreakProvider.recordActivity RPC fallback: $e');
      }
    }

    if (!syncedFromServer) {
      final now = DateTime.now();
      final logs = await _prayerRepo.getLogsInRange(
        userId: userId,
        from: now.subtract(const Duration(days: 120)),
        to: now,
      );
      final allFive = StreakService.computeAllFiveStreak(logs, now: now);
      final fajr = StreakService.computeFajrStreak(logs, now: now);
      _allFiveStreak = allFive.current;
      _longestAllFiveStreak =
          math.max(_longestAllFiveStreak, allFive.longest);
      _lastActiveDate = allFive.lastActiveDate;
      _fajrStreak = fajr.current;
      _longestFajrStreak = math.max(_longestFajrStreak, fajr.longest);
      _fajrLastActiveDate = fajr.lastActiveDate;
    }

    notifyListeners();

    for (final m in AppConfig.streakMilestones) {
      if (oldStreak < m && _allFiveStreak >= m) return m;
    }
    return null;
  }

  Future<int?> checkAndHandleLoss({required String userId}) async {
    if (_lastActiveDate == null) return null;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final last = DateTime(
      _lastActiveDate!.year,
      _lastActiveDate!.month,
      _lastActiveDate!.day,
    );
    final daysDiff = today.difference(last).inDays;

    if (daysDiff >= 2 && _allFiveStreak > 0) {
      final lost = _allFiveStreak;
      _allFiveStreak = 0;
      final client = _resolveClient();
      if (client != null) {
        try {
          await client.rpc('recompute_streak', params: {'p_user_id': userId});
        } catch (_) {}
      }
      notifyListeners();
      return lost;
    }
    return null;
  }

  bool _applyRpcResult(dynamic res) {
    if (res is! Map) return false;
    final map = Map<String, dynamic>.from(res);
    final hasNewFormat = map.containsKey('all_five_streak');
    if (hasNewFormat) {
      final allFiveCurrent = (map['all_five_streak'] as num?)?.toInt() ?? 0;
      final allFiveLongest = (map['all_five_longest'] as num?)?.toInt() ?? 0;
      final fajrCurrent = (map['fajr_streak'] as num?)?.toInt() ?? 0;
      final fajrLongest = (map['fajr_longest'] as num?)?.toInt() ?? 0;

      _allFiveStreak = allFiveCurrent;
      _longestAllFiveStreak = math.max(_longestAllFiveStreak, allFiveLongest);
      _fajrStreak = fajrCurrent;
      _longestFajrStreak = math.max(_longestFajrStreak, fajrLongest);
      return true;
    }

    // Backward-compatible pre-028 response only updates longest floor.
    final serverLongest = (map['longest'] as num?)?.toInt();
    if (serverLongest != null) {
      _longestAllFiveStreak = math.max(_longestAllFiveStreak, serverLongest);
    }
    return false;
  }

  void clear() {
    _allFiveStreak = 0;
    _longestAllFiveStreak = 0;
    _lastActiveDate = null;
    _fajrStreak = 0;
    _longestFajrStreak = 0;
    _fajrLastActiveDate = null;
    notifyListeners();
  }
}
