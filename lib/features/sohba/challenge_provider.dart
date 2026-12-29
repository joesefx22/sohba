import 'package:flutter/foundation.dart';

import 'challenge.dart';
import 'challenge_repository.dart';

class ChallengeProvider extends ChangeNotifier {
  late final ChallengeRepository _repo;
  List<Challenge> _challenges = [];
  final Map<String, List<ChallengeParticipant>> _participants = {};
  bool _loading = false;

  ChallengeProvider([ChallengeRepository? repo]) {
    _repo = repo ?? ChallengeRepository();
  }

  List<Challenge> get challenges => List.unmodifiable(_challenges);
  bool get loading => _loading;
  List<ChallengeParticipant> participantsOf(String id) =>
      _participants[id] ?? const [];

  Future<void> loadForGroup(String groupId) async {
    _loading = true;
    notifyListeners();
    try {
      _challenges = await _repo.getForGroup(groupId);
      for (final c in _challenges) {
        _participants[c.id] = await _repo.getParticipants(c.id);
      }
    } catch (e) {
      debugPrint('ChallengeProvider.loadForGroup: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<List<Map<String, dynamic>>> loadAvailableGroups() async {
    try {
      return await _repo.getAvailableGroups();
    } catch (e) {
      debugPrint('ChallengeProvider.loadAvailableGroups: $e');
      return const [];
    }
  }

  /// Single-group challenge creation (usable by group admins).
  Future<void> create({
    required String groupId,
    required String userId,
    required String title,
    required String type,
    required int targetDays,
  }) async {
    final c = await _repo.create(
      groupId: groupId,
      userId: userId,
      title: title,
      type: type,
      targetDays: targetDays,
    );
    _challenges = [..._challenges, c];
    await _repo.join(challengeId: c.id, userId: userId);
    await loadForGroup(groupId);
  }

  /// Create multi-group challenge via RPC (system admin only).
  Future<String?> createMultiGroup({
    required String groupId,
    required String title,
    required String type,
    required String dailyTime,
    required int targetDays,
    required List<String> groupIds,
  }) async {
    final id = await _repo.createMultiGroup(
      title: title,
      type: type,
      dailyTime: dailyTime,
      targetDays: targetDays,
      groupIds: groupIds,
    );
    await loadForGroup(groupId);
    return id;
  }

  Future<void> join({
    required String challengeId,
    required String userId,
    required String groupId,
  }) async {
    await _repo.join(challengeId: challengeId, userId: userId);
    await loadForGroup(groupId);
  }

  /// Finalize + notify all participants (system admin only).
  /// Returns winner name.
  Future<String> finalize({
    required String challengeId,
    required String groupId,
  }) async {
    final winner = await _repo.finalizeAndNotify(challengeId);
    await loadForGroup(groupId);
    return winner;
  }
}
