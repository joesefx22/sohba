import 'youtube_utils.dart';

export 'youtube_utils.dart';

class DailyLesson {
  final String id;
  final String title;
  final String? audioUrl;
  final String? videoUrl;
  final int? durationSeconds;
  final String? transcript;
  final String? sourceId;
  final String? organizationId;
  final DateTime? publishDate;

  const DailyLesson({
    required this.id,
    required this.title,
    this.audioUrl,
    this.videoUrl,
    this.durationSeconds,
    this.transcript,
    this.sourceId,
    this.organizationId,
    this.publishDate,
  });

  String get durationLabel {
    final s = durationSeconds ?? 0;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:'
        '${(s % 60).toString().padLeft(2, '0')}';
  }

  /// Extracted 11-character YouTube video ID if [videoUrl] is a YouTube link.
  String? get youtubeId => extractYouTubeId(videoUrl);

  /// YouTube `hqdefault.jpg` thumbnail URL if [videoUrl] is a YouTube link.
  String? get youtubeThumbnail {
    final id = youtubeId;
    return id == null ? null : youtubeThumbnailUrl(id);
  }

  bool get isGlobal => organizationId == null || organizationId!.isEmpty;

  factory DailyLesson.fromJson(Map<String, dynamic> j) => DailyLesson(
        id: j['id'] as String,
        title: j['title'] as String,
        audioUrl: j['audio_url'] as String?,
        videoUrl: j['video_url'] as String?,
        durationSeconds: (j['duration_seconds'] as num?)?.toInt(),
        transcript: j['transcript'] as String?,
        sourceId: j['source_id'] as String?,
        organizationId: j['organization_id'] as String?,
        publishDate: j['publish_date'] != null
            ? DateTime.tryParse(j['publish_date'].toString())
            : null,
      );
}
