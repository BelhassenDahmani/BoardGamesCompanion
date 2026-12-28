final RegExp _videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// A link to a video, as pasted by the user.
class VideoLink {
  const VideoLink._(this.url, this.youTubeId);

  /// Null when [text] isn't a link to a web page.
  static VideoLink? tryParse(String text) {
    final trimmed = text.trim();
    final hasScheme = trimmed.contains('://');
    final uri = Uri.tryParse(hasScheme ? trimmed : 'https://$trimmed');
    if (uri == null || !const {'http', 'https'}.contains(uri.scheme) || !uri.host.contains('.')) {
      return null;
    }

    final secureUri = uri.replace(scheme: 'https');
    final url = secureUri.toString();
    return url.contains(' ') || url.length > 500 ? null : VideoLink._(url, _youTubeIdOf(secureUri));
  }

  final String url;

  /// Null for other sites and for playlists.
  final String? youTubeId;

  String? get thumbnailUrl =>
      youTubeId == null ? null : 'https://i.ytimg.com/vi/$youTubeId/mqdefault.jpg';

  static String? _youTubeIdOf(Uri uri) {
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^(www|m|music)\.'), '');
    final segments = uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
    final id = switch (host) {
      'youtu.be' => segments.firstOrNull,
      'youtube.com' => segments.length > 1 &&
              const {'shorts', 'live', 'embed'}.contains(segments.first)
          ? segments[1]
          : uri.queryParameters['v'],
      _ => null,
    };
    return id != null && _videoId.hasMatch(id) ? id : null;
  }
}
