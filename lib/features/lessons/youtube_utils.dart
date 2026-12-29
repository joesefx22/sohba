/// Pure helpers for parsing YouTube video URLs and building thumbnail URLs.
///
/// Supported URL patterns:
/// - `youtube.com/watch?v=<id>` (including `www.`, `m.`, `music.`)
/// - `youtu.be/<id>`
/// - `youtube.com/shorts/<id>`
/// - `youtube.com/embed/<id>` (and `youtube-nocookie.com/embed/<id>`)
/// - `youtube.com/live/<id>`
final RegExp _youtubeIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// Extracts the 11-character YouTube video ID from [url], or returns `null`
/// if [url] is null, blank, malformed, or not a supported YouTube link.
String? extractYouTubeId(String? url) {
  if (url == null) return null;
  final trimmed = url.trim();
  if (trimmed.isEmpty) return null;

  final normalized =
      trimmed.contains('://') ? trimmed : 'https://$trimmed';
  final uri = Uri.tryParse(normalized);
  if (uri == null || !uri.hasAuthority) return null;

  var host = uri.host.toLowerCase();
  for (final prefix in const ['www.', 'm.', 'music.']) {
    if (host.startsWith(prefix)) {
      host = host.substring(prefix.length);
      break;
    }
  }

  String? candidate;
  final segments =
      uri.pathSegments.where((segment) => segment.isNotEmpty).toList();

  if (host == 'youtu.be') {
    if (segments.isNotEmpty) {
      candidate = segments.first;
    }
  } else if (host == 'youtube.com' || host == 'youtube-nocookie.com') {
    if (segments.isEmpty || segments.first == 'watch') {
      candidate = uri.queryParameters['v'];
    } else if ((segments.first == 'shorts' ||
            segments.first == 'embed' ||
            segments.first == 'live') &&
        segments.length >= 2) {
      candidate = segments[1];
    }
  } else {
    return null;
  }

  if (candidate == null || !_youtubeIdPattern.hasMatch(candidate)) {
    return null;
  }
  return candidate;
}

/// Returns the high-quality 16:9 YouTube thumbnail URL for a valid [videoId].
String youtubeThumbnailUrl(String videoId) =>
    'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
