import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/features/prayer/prayer_log.dart';
import 'lock_state.dart';

class LockService {
  LockService._();

  static Future<LockState> fetchProfileLockState(String userId) async {
    final profile = await Supabase.instance.client
        .from('profiles')
        .select('is_locked, locked_at, locked_reason, locked_prayer, locked_date')
        .eq('id', userId)
        .maybeSingle()
        .timeout(const Duration(seconds: 8));
    return LockState.fromProfile(profile);
  }

  static Future<List<PrayerLog>> fetchUnrepentedMissedPrayers(
    String userId,
  ) async {
    try {
      final res = await Supabase.instance.client
          .rpc(
            'get_unrepented_missed_prayers',
            params: {'p_user_id': userId},
          )
          .timeout(const Duration(seconds: 8));

      if (res is! List) return const [];
      return res
          .whereType<Map>()
          .map((row) => PrayerLog.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      debugPrint('LockService.fetchUnrepentedMissedPrayers: $e');
      return const [];
    }
  }

  static Future<Map<String, dynamic>> completeQadaAndUnlock({
    required String userId,
    List<String>? prayerLogIds,
  }) async {
    final res = await Supabase.instance.client
        .rpc(
          'complete_qada_and_unlock',
          params: {
            'p_user_id': userId,
            'p_prayer_log_ids': prayerLogIds,
          },
        )
        .timeout(const Duration(seconds: 10));

    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return const {'unlocked': true, 'qada_count': 0, 'sayyiat_cleared': 0};
  }

  static LockState readFrom(Map<String, dynamic>? profile) =>
      LockState.fromProfile(profile);
}
