import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/data/local/local_prayer_store.dart';
import 'package:sohba/core/data/local/local_prefs.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/features/qiyam/qiyam_repository.dart';
import 'badge.dart';
import 'badge_engine.dart';
import 'badge_repository.dart';
import 'title_provider.dart';

class BadgeProvider extends ChangeNotifier {
  late final BadgeRepository _repo;
  late final QiyamRepository _qiyamRepo;

  List<Badge> _allBadges = [];
  final Map<String, DateTime> _unlockedAt = {};
  BadgeContext _context = const BadgeContext();
  Badge? _justUnlocked;
  bool _loading = false;

  BadgeProvider() {
    final client = Supabase.instance.client;
    _repo = BadgeRepository(client);
    _qiyamRepo = QiyamRepository(client);
  }

  List<Badge> get allBadges => List.unmodifiable(_allBadges);
  Set<String> get unlockedIds => Set.unmodifiable(_unlockedAt.keys);
  BadgeContext get badgeContext => _context;
  Badge? get justUnlocked => _justUnlocked;
  bool get loading => _loading;

  bool isUnlocked(String badgeId) => _unlockedAt.containsKey(badgeId);
  DateTime? unlockedAt(String badgeId) => _unlockedAt[badgeId];

  int get unlockedCount => _unlockedAt.length;
  int get totalCount => _allBadges.length;
  double get completionPercent =>
      totalCount == 0 ? 0 : (unlockedCount / totalCount).clamp(0.0, 1.0);

  List<Badge> byCategory(BadgeCategory category) => _allBadges
      .where((b) => b.category == category && (!b.isSecret || isUnlocked(b.id)))
      .toList();

  List<Badge> get visibleBadges =>
      _allBadges.where((b) => !b.isSecret || isUnlocked(b.id)).toList();

  List<Badge> get unlockedBadges =>
      _allBadges.where((b) => isUnlocked(b.id)).toList();

  /// Computes real live progress for [badge] from the current [BadgeContext].
  BadgeProgress progressFor(Badge badge) => BadgeEngine.progressFor(
        badge,
        _context,
        isUnlocked: isUnlocked(badge.id),
      );

  /// Locked non-secret badges ordered by highest real progress ratio first,
  /// then by attainability (tier and target size).
  List<Badge> get nearlyUnlockedBadges {
    final locked = _allBadges
        .where((b) => !isUnlocked(b.id) && !b.isSecret)
        .toList();
    if (locked.isEmpty) return const [];

    locked.sort((a, b) {
      final pa = progressFor(a);
      final pb = progressFor(b);
      final ratioCmp = pb.ratio.compareTo(pa.ratio);
      if (ratioCmp != 0) return ratioCmp;

      final tierCmp = a.tier.sortOrder.compareTo(b.tier.sortOrder);
      if (tierCmp != 0) return tierCmp;

      return pa.target.compareTo(pb.target);
    });

    final started = locked.where((b) => progressFor(b).ratio > 0).toList();
    if (started.isNotEmpty) return started;
    return locked.take(6).toList();
  }

  /// Highest-progress locked non-secret badge — powers `HomePage`'s
  /// `_NextAchievementCard`.
  Badge? get closestLockedBadge {
    final locked = _allBadges
        .where((b) => !isUnlocked(b.id) && !b.isSecret)
        .toList();
    if (locked.isEmpty) return null;

    locked.sort((a, b) {
      final pa = progressFor(a);
      final pb = progressFor(b);
      final ratioCmp = pb.ratio.compareTo(pa.ratio);
      if (ratioCmp != 0) return ratioCmp;

      final tierCmp = a.tier.sortOrder.compareTo(b.tier.sortOrder);
      if (tierCmp != 0) return tierCmp;

      return pa.target.compareTo(pb.target);
    });
    return locked.first;
  }

  /// Instant offline hydration from [LocalPrefs] before any network round-trip.
  Future<void> loadCachedForUser(String userId) async {
    try {
      final cachedBadges = await _repo.getCachedBadges();
      final cachedUserBadges = await _repo.getCachedUserBadges(userId);
      final cachedCtx = await _repo.getCachedBadgeContext(userId);

      var changed = false;
      if (cachedBadges.isNotEmpty && _allBadges.isEmpty) {
        _allBadges = cachedBadges;
        changed = true;
      }
      if (cachedUserBadges.isNotEmpty && _unlockedAt.isEmpty) {
        for (final ub in cachedUserBadges) {
          _unlockedAt[ub.badgeId] = ub.unlockedAt;
        }
        changed = true;
      }
      if (cachedCtx != null) {
        _context = cachedCtx;
        changed = true;
      } else {
        _context = await _computeLocalFallbackContext(userId: userId);
        changed = true;
      }

      if (changed) notifyListeners();
    } catch (e) {
      debugPrint('BadgeProvider.loadCachedForUser: $e');
    }
  }

  /// Loads catalog, user unlocks, and live [BadgeContext] (with instant cached
  /// hydration and graceful offline fallback).
  Future<void> loadForUser(String userId) async {
    await loadCachedForUser(userId);

    _loading = true;
    notifyListeners();

    try {
      final results = await Future.wait<dynamic>([
        _repo.getAllBadges(),
        _repo.getUserBadges(userId),
      ]);

      _allBadges = results[0] as List<Badge>;
      final userBadges = results[1] as List<UserBadge>;

      _unlockedAt
        ..clear()
        ..addAll({for (final b in userBadges) b.badgeId: b.unlockedAt});
    } catch (e) {
      debugPrint('BadgeProvider.loadForUser catalog/unlocks error: $e');
    }

    await refreshContext(userId, notify: false);

    _loading = false;
    notifyListeners();
  }

  /// Refreshes [BadgeContext] from `get_user_badge_context` RPC, falling back
  /// cleanly to local computation from [LocalPrayerStore] / cached profile /
  /// [QiyamRepository] when offline or before migration 027 is applied.
  Future<BadgeContext> refreshContext(
    String userId, {
    int? fallbackOverallStreak,
    int? fallbackTotalHasanat,
    Map<String, int>? fallbackHabitStreaks,
    bool notify = true,
  }) async {
    try {
      _context = await _repo.getUserBadgeContext(userId);
    } catch (e) {
      debugPrint(
        'BadgeProvider.refreshContext RPC fallback (offline or pre-027): $e',
      );
      _context = await _computeLocalFallbackContext(
        userId: userId,
        fallbackOverallStreak: fallbackOverallStreak,
        fallbackTotalHasanat: fallbackTotalHasanat,
        fallbackHabitStreaks: fallbackHabitStreaks,
      );
      await _repo.saveCachedBadgeContext(userId, _context);
    }

    if (notify) notifyListeners();
    return _context;
  }

  /// Refreshes live [BadgeContext], evaluates all locked simple & compound
  /// badges via [BadgeEngine], unlocks newly satisfied badges via server RPC
  /// (with offline [SyncQueue] fallback), syncs [TitleProvider] if provided,
  /// and returns newly unlocked badges.
  Future<List<Badge>> refreshContextAndEvaluate(
    String userId, {
    TitleProvider? titleProvider,
    int? fallbackOverallStreak,
    int? fallbackTotalHasanat,
    Map<String, int>? fallbackHabitStreaks,
  }) async {
    if (_allBadges.isEmpty) {
      await loadForUser(userId);
    } else {
      await refreshContext(
        userId,
        fallbackOverallStreak: fallbackOverallStreak,
        fallbackTotalHasanat: fallbackTotalHasanat,
        fallbackHabitStreaks: fallbackHabitStreaks,
        notify: false,
      );
    }

    final newlyUnlocked = <Badge>[];

    for (final badge in _allBadges) {
      if (_unlockedAt.containsKey(badge.id)) continue;

      if (BadgeEngine.isSatisfied(badge, _context)) {
        await _repo.unlockBadge(userId: userId, badgeId: badge.id);
        _unlockedAt[badge.id] = DateTime.now();
        newlyUnlocked.add(badge);
      }
    }

    if (newlyUnlocked.isNotEmpty) {
      _justUnlocked = newlyUnlocked.first;
      await _repo.saveCachedUserBadges(
        userId,
        _unlockedAt.entries
            .map((e) => UserBadge(badgeId: e.key, unlockedAt: e.value))
            .toList(),
      );

      if (titleProvider != null) {
        try {
          if (titleProvider.all.isEmpty) {
            await titleProvider.loadForUser(userId);
          }
          await titleProvider.syncFromBadges(userId, unlockedIds);
        } catch (e) {
          debugPrint('BadgeProvider title sync error: $e');
        }
      }
    }

    notifyListeners();
    return newlyUnlocked;
  }

  /// Legacy compatibility helper computing context directly from provided logs.
  Future<List<Badge>> evaluateAndUnlock({
    required String userId,
    required List<PrayerLog> recentLogs,
    Map<String, Map<String, dynamic>> qiyamLogsByDate = const {},
    TitleProvider? titleProvider,
  }) async {
    _context = BadgeEngine.compute(
      prayerLogs: recentLogs,
      qiyamLogsByDate: qiyamLogsByDate,
    );
    await _repo.saveCachedBadgeContext(userId, _context);

    final unlocked = <Badge>[];
    for (final badge in _allBadges) {
      if (_unlockedAt.containsKey(badge.id)) continue;
      if (BadgeEngine.isSatisfied(badge, _context)) {
        await _repo.unlockBadge(userId: userId, badgeId: badge.id);
        _unlockedAt[badge.id] = DateTime.now();
        unlocked.add(badge);
      }
    }

    if (unlocked.isNotEmpty) {
      _justUnlocked = unlocked.first;
      if (titleProvider != null) {
        await titleProvider.syncFromBadges(userId, unlockedIds);
      }
    }
    notifyListeners();
    return unlocked;
  }

  Future<BadgeContext> _computeLocalFallbackContext({
    required String userId,
    int? fallbackOverallStreak,
    int? fallbackTotalHasanat,
    Map<String, int>? fallbackHabitStreaks,
  }) async {
    final allLocalLogs = await LocalPrayerStore.instance.all();
    final userLogs = allLocalLogs.where((l) => l.userId == userId).toList();

    final cachedProfile =
        await LocalPrefs.instance.getCachedProfile(expectedUserId: userId);
    final profileHasanat = fallbackTotalHasanat ??
        (cachedProfile?['total_hasanat'] as num?)?.toInt();
    final profileStreak = fallbackOverallStreak ??
        (cachedProfile?['current_streak'] as num?)?.toInt();
    final profileLongest =
        (cachedProfile?['longest_streak'] as num?)?.toInt();

    Map<String, Map<String, dynamic>> qiyamMap = const {};
    try {
      qiyamMap = await _qiyamRepo
          .getRange(userId: userId, days: 35)
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // Offline — continue gracefully with prayer logs & cached context.
    }

    final computed = BadgeEngine.compute(
      prayerLogs: userLogs,
      qiyamLogsByDate: qiyamMap,
      profileTotalHasanat: profileHasanat,
      fallbackOverallStreak: profileStreak,
      fallbackLongestStreak: profileLongest,
      habitStreaks: fallbackHabitStreaks ?? const {},
    );

    // If offline qiyam fetch returned empty but we had a cached context with
    // richer server data, preserve non-zero server-only fields gracefully.
    if (qiyamMap.isEmpty) {
      final cached = await _repo.getCachedBadgeContext(userId);
      if (cached != null) {
        return BadgeContext(
          fajrCongregationStreak: computed.fajrCongregationStreak > 0
              ? computed.fajrCongregationStreak
              : cached.fajrCongregationStreak,
          allPrayersOnTimeDays: computed.allPrayersOnTimeDays > 0
              ? computed.allPrayersOnTimeDays
              : cached.allPrayersOnTimeDays,
          qiyamStreak: computed.qiyamStreak > 0
              ? computed.qiyamStreak
              : cached.qiyamStreak,
          athkarStreak: computed.athkarStreak > 0
              ? computed.athkarStreak
              : cached.athkarStreak,
          overallStreak: computed.overallStreak > 0
              ? computed.overallStreak
              : cached.overallStreak,
          longestStreak: computed.longestStreak > cached.longestStreak
              ? computed.longestStreak
              : cached.longestStreak,
          totalHasanat: computed.totalHasanat > cached.totalHasanat
              ? computed.totalHasanat
              : cached.totalHasanat,
          weeklyPrayersCount:
              computed.weeklyPrayersCount > cached.weeklyPrayersCount
                  ? computed.weeklyPrayersCount
                  : cached.weeklyPrayersCount,
          fajrMosqueDays: computed.fajrMosqueDays > cached.fajrMosqueDays
              ? computed.fajrMosqueDays
              : cached.fajrMosqueDays,
          weeklyJamaahCount:
              computed.weeklyJamaahCount > cached.weeklyJamaahCount
                  ? computed.weeklyJamaahCount
                  : cached.weeklyJamaahCount,
          weeklyMosqueCount:
              computed.weeklyMosqueCount > cached.weeklyMosqueCount
                  ? computed.weeklyMosqueCount
                  : cached.weeklyMosqueCount,
          weeklyHasanat: computed.weeklyHasanat > cached.weeklyHasanat
              ? computed.weeklyHasanat
              : cached.weeklyHasanat,
          monthlyJamaahCount:
              computed.monthlyJamaahCount > cached.monthlyJamaahCount
                  ? computed.monthlyJamaahCount
                  : cached.monthlyJamaahCount,
          bestDailySunnahRakat: computed.bestDailySunnahRakat > 0
              ? computed.bestDailySunnahRakat
              : cached.bestDailySunnahRakat,
          hasDuhaRecent: computed.hasDuhaRecent || cached.hasDuhaRecent,
          duhaDaysWeek: computed.duhaDaysWeek > 0
              ? computed.duhaDaysWeek
              : cached.duhaDaysWeek,
          recentDayFacts: _mergeDayFacts(
            cached.recentDayFacts,
            computed.recentDayFacts,
          ),
          computedAt: DateTime.now(),
        );
      }
    }

    return computed;
  }

  static Map<String, List<String>> _mergeDayFacts(
    Map<String, List<String>> base,
    Map<String, List<String>> overlay,
  ) {
    final merged = <String, Set<String>>{
      for (final e in base.entries) e.key: e.value.toSet(),
    };
    for (final e in overlay.entries) {
      merged.putIfAbsent(e.key, () => <String>{}).addAll(e.value);
    }
    return {
      for (final e in merged.entries) e.key: (e.value.toList()..sort()),
    };
  }

  void clearJustUnlocked() {
    _justUnlocked = null;
    notifyListeners();
  }

  void clear() {
    _allBadges = [];
    _unlockedAt.clear();
    _context = const BadgeContext();
    _justUnlocked = null;
    notifyListeners();
  }
}
