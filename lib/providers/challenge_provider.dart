import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/challenge.dart';
import '../services/challenge_service.dart';

class ChallengeProvider extends ChangeNotifier {
  List<Challenge> _challenges = [];
  final Map<String, List<ChallengeParticipant>> _participants = {};
  bool _loading = false;

  List<Challenge> get challenges => List.unmodifiable(_challenges);
  bool get loading => _loading;
  List<ChallengeParticipant> participantsOf(String id) =>
      _participants[id] ?? const [];

  Future<void> loadForGroup(String groupId) async {
    _loading = true;
    notifyListeners();
    try {
      _challenges = await ChallengeService.forGroup(groupId);
      for (final c in _challenges) {
        _participants[c.id] = await ChallengeService.participants(c.id);
      }
    } catch (e) {
      debugPrint('ChallengeProvider.loadForGroup: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Legacy single-group create (still works). UI now uses the RPC directly.
  Future<void> create({
    required String groupId,
    required String userId,
    required String title,
    required String type,
    required int targetDays,
  }) async {
    final c = await ChallengeService.create(
      groupId: groupId,
      userId: userId,
      title: title,
      type: type,
      targetDays: targetDays,
    );
    _challenges = [..._challenges, c];
    await ChallengeService.join(challengeId: c.id, userId: userId);
    await loadForGroup(groupId);
  }

  /// ✅ NEW: Create multi-group challenge via RPC (admin only).
  /// Returns the new challenge id, or null on error.
  Future<String?> createMultiGroup({
    required String groupId,
    required String title,
    required String type,
    required String dailyTime, // "HH:mm"
    required int targetDays,
    required List<String> groupIds,
  }) async {
    try {
      final res = await Supabase.instance.client.rpc(
        'create_multi_group_challenge',
        params: {
          'p_title': title,
          'p_type': type,
          'p_daily_time': dailyTime,
          'p_target_days': targetDays,
          'p_group_ids': groupIds,
        },
      );
      await loadForGroup(groupId);
      return res as String?;
    } catch (e) {
      debugPrint('ChallengeProvider.createMultiGroup: $e');
      return null;
    }
  }

  Future<void> join({
    required String challengeId,
    required String userId,
    required String groupId,
  }) async {
    await ChallengeService.join(challengeId: challengeId, userId: userId);
    await loadForGroup(groupId);
  }

  /// ✅ NEW: Finalize + notify all participants. Returns winner name.
  Future<String?> finalize({
    required String challengeId,
    required String groupId,
  }) async {
    try {
      final res = await Supabase.instance.client.rpc(
        'finalize_challenge_and_notify',
        params: {'p_challenge_id': challengeId},
      );
      await loadForGroup(groupId);
      return res as String?;
    } catch (e) {
      debugPrint('ChallengeProvider.finalize: $e');
      return null;
    }
  }
}