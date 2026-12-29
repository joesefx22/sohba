class Challenge {
  final String id;
  final String groupId;
  final String? organizationId;
  final String title;
  final String type;
  final int targetDays;
  final DateTime startsAt;
  final DateTime endsAt;
  final int participantCount;
  final String status;
  final String? winnerName;

  const Challenge({
    required this.id,
    required this.groupId,
    this.organizationId,
    required this.title,
    required this.type,
    required this.targetDays,
    required this.startsAt,
    required this.endsAt,
    this.participantCount = 0,
    this.status = 'active',
    this.winnerName,
  });

  bool get isFinished => status == 'finished';

  factory Challenge.fromJson(Map<String, dynamic> j) => Challenge(
        id: j['id'] as String,
        groupId: j['group_id'] as String,
        organizationId: j['organization_id'] as String?,
        title: j['title'] as String,
        type: j['type'] as String,
        targetDays: (j['target_days'] as num).toInt(),
        startsAt: DateTime.parse(j['starts_at'] as String),
        endsAt: DateTime.parse(j['ends_at'] as String),
        participantCount: (j['participant_count'] as num?)?.toInt() ?? 0,
        status: (j['status'] as String?) ?? 'active',
        winnerName: j['winner_name'] as String?,
      );
}

class ChallengeParticipant {
  final String challengeId;
  final String userId;
  final int progress;
  final bool completed;

  const ChallengeParticipant({
    required this.challengeId,
    required this.userId,
    required this.progress,
    required this.completed,
  });

  factory ChallengeParticipant.fromJson(Map<String, dynamic> j) =>
      ChallengeParticipant(
        challengeId: j['challenge_id'] as String,
        userId: j['user_id'] as String,
        progress: (j['progress'] as num?)?.toInt() ?? 0,
        completed: j['completed'] == true,
      );
}
