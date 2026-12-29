import 'challenge.dart';
import 'challenge_repository.dart';

/// Thin static façade delegating to [ChallengeRepository].
class ChallengeService {
  ChallengeService._();

  static ChallengeRepository get _repo => ChallengeRepository();

  static Future<List<Challenge>> forGroup(String groupId) =>
      _repo.getForGroup(groupId);

  static Future<Challenge> create({
    required String groupId,
    required String userId,
    required String title,
    required String type,
    required int targetDays,
  }) =>
      _repo.create(
        groupId: groupId,
        userId: userId,
        title: title,
        type: type,
        targetDays: targetDays,
      );

  static Future<void> join({
    required String challengeId,
    required String userId,
  }) =>
      _repo.join(challengeId: challengeId, userId: userId);

  static Future<List<ChallengeParticipant>> participants(String challengeId) =>
      _repo.getParticipants(challengeId);

  static Future<int> advanceOnPrayer({
    required String userId,
    required String prayer,
  }) =>
      _repo.advanceOnPrayer(userId: userId, prayer: prayer);
}
