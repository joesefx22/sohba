import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/data/local/local_prefs.dart';
import 'package:sohba/core/data/sync/sync_queue.dart';
import 'package:sohba/core/data/sync/sync_service.dart';
import 'badge.dart';

class BadgeRepository {
  final SupabaseClient _client;
  final LocalPrefs _prefs;

  BadgeRepository(this._client, [LocalPrefs? prefs])
      : _prefs = prefs ?? LocalPrefs.instance;

  /// Fetches the full badge catalog with joined authentic [BadgeSource]
  /// metadata and persists it locally for instant offline rendering.
  Future<List<Badge>> getAllBadges() async {
    List<dynamic> rows;
    try {
      rows = await _client
          .from('badges')
          .select('*, source:sources(id, text_ar, reference, grade, url)')
          .order('category')
          .order('target_value', ascending: true)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Safe fallback if the `sources` relation is unavailable.
      rows = await _client
          .from('badges')
          .select()
          .order('tier')
          .timeout(const Duration(seconds: 10));
    }

    final badges = rows
        .whereType<Map>()
        .map((e) => Badge.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    badges.sort((a, b) {
      final tierCmp = a.tier.sortOrder.compareTo(b.tier.sortOrder);
      if (tierCmp != 0) return tierCmp;
      return (a.targetValue ?? 0).compareTo(b.targetValue ?? 0);
    });

    await _prefs.saveCachedBadges(badges.map((b) => b.toJson()).toList());
    return badges;
  }

  Future<List<Badge>> getCachedBadges() async {
    final raw = await _prefs.getCachedBadges();
    final out = <Badge>[];
    for (final map in raw) {
      try {
        out.add(Badge.fromJson(map));
      } catch (e) {
        debugPrint('BadgeRepository skipping cached badge: $e');
      }
    }
    return out;
  }

  Future<List<UserBadge>> getUserBadges(String userId) async {
    final res = await _client
        .from('user_badges')
        .select()
        .eq('user_id', userId)
        .order('unlocked_at', ascending: false)
        .timeout(const Duration(seconds: 10));

    final list = (res as List)
        .whereType<Map>()
        .map((e) => UserBadge.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    await _prefs.saveCachedUserBadges(
      userId,
      list.map((b) => b.toJson()).toList(),
    );
    return list;
  }

  Future<List<UserBadge>> getCachedUserBadges(String userId) async {
    final raw = await _prefs.getCachedUserBadges(expectedUserId: userId);
    final out = <UserBadge>[];
    for (final map in raw) {
      try {
        out.add(UserBadge.fromJson(map));
      } catch (e) {
        debugPrint('BadgeRepository skipping cached user badge: $e');
      }
    }
    return out;
  }

  /// Fetches live server-aligned [BadgeContext] in ONE RPC round-trip
  /// (`get_user_badge_context`, migration 027).
  Future<BadgeContext> getUserBadgeContext(String userId) async {
    final res = await _client
        .rpc('get_user_badge_context', params: {'p_user_id': userId})
        .timeout(const Duration(seconds: 10));

    if (res is! Map) {
      throw StateError('Unexpected get_user_badge_context payload: $res');
    }
    final ctx = BadgeContext.fromJson(Map<String, dynamic>.from(res));
    await saveCachedBadgeContext(userId, ctx);
    return ctx;
  }

  Future<BadgeContext?> getCachedBadgeContext(String userId) async {
    final raw = await _prefs.getCachedBadgeContext(expectedUserId: userId);
    if (raw == null) return null;
    try {
      return BadgeContext.fromJson(raw);
    } catch (e) {
      debugPrint('BadgeRepository.getCachedBadgeContext parse error: $e');
      return null;
    }
  }

  Future<void> saveCachedBadgeContext(String userId, BadgeContext ctx) =>
      _prefs.saveCachedBadgeContext(userId, ctx.toJson());

  Future<void> saveCachedUserBadges(String userId, List<UserBadge> badges) =>
      _prefs.saveCachedUserBadges(
        userId,
        badges.map((b) => b.toJson()).toList(),
      );

  /// Unlocks [badgeId] via server RPC `unlock_badge`. When offline or if the
  /// immediate call fails transiently, queues an idempotent RPC in [SyncQueue]
  /// so the unlock syncs reliably when connectivity returns.
  Future<void> unlockBadge({
    required String userId,
    required String badgeId,
  }) async {
    try {
      await _client
          .rpc(
            'unlock_badge',
            params: {
              'p_user_id': userId,
              'p_badge_id': badgeId,
            },
          )
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('BadgeRepository.unlockBadge queueing offline sync: $e');
      await SyncQueue.instance.enqueue(
        SyncItem.rpc(
          id: 'unlock_badge_${userId}_${badgeId}_${DateTime.now().microsecondsSinceEpoch}',
          rpcName: 'unlock_badge',
          dedupeKey: 'unlock_badge_${userId}_$badgeId',
          params: {
            'p_user_id': userId,
            'p_badge_id': badgeId,
          },
        ),
      );
      SyncService.instance.kick();
    }
  }
}
