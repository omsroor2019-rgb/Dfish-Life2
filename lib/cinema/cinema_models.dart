/// Lightweight, defensive models for the CloudWave cinema catalogue.
/// The API has several possible response envelopes; parsing is intentionally
/// tolerant while never fabricating IDs, artwork, or playback URLs.
class CinemaMediaItem {
  const CinemaMediaItem({
    required this.id,
    required this.title,
    required this.type,
    this.posterUrl = '',
    this.backdropUrl = '',
    this.overview = '',
    this.year = '',
    this.rating,
    this.embedUrl = '',
    this.raw = const <String, dynamic>{},
  });

  final String id;
  final String title;
  final CinemaMediaType type;
  final String posterUrl;
  final String backdropUrl;
  final String overview;
  final String year;
  final double? rating;
  final String embedUrl;
  final Map<String, dynamic> raw;

  factory CinemaMediaItem.fromJson(
    Map<String, dynamic> json, {
    required CinemaMediaType type,
  }) {
    final source = _unwrapMap(json);
    final id = _firstText(source, const [
      'id', 'movie_id', 'movieId', 'series_id', 'seriesId', 'tmdb_id', 'tmdbId',
    ]);
    final title = _firstText(source, const [
      'title', 'name', 'original_title', 'originalTitle',
    ], fallback: 'بدون عنوان');
    final poster = _firstText(source, const [
      'poster', 'poster_url', 'posterUrl', 'poster_path', 'posterPath',
      'poster_image', 'posterImage', 'image', 'image_url', 'imageUrl',
      'thumbnail', 'cover', 'cover_url', 'coverUrl',
    ]);
    final backdrop = _firstText(source, const [
      'backdrop', 'backdrop_url', 'backdropUrl', 'backdrop_path', 'backdropPath',
      'backdrop_image', 'backdropImage',
    ]);
    final release = _firstText(source, const [
      'release_date', 'releaseDate', 'first_air_date', 'firstAirDate', 'year',
    ]);
    final ratingText = _firstText(source, const [
      'rating', 'vote_average', 'voteAverage', 'score',
    ]);
    final rating = double.tryParse(ratingText);
    final embed = _firstText(source, const [
      'embed', 'embed_url', 'embedUrl', 'player_url', 'playerUrl',
    ]);

    return CinemaMediaItem(
      id: id,
      title: title,
      type: type,
      posterUrl: _absoluteImageUrl(poster),
      backdropUrl: _absoluteImageUrl(backdrop),
      overview: _firstText(source, const [
        'overview', 'description', 'plot', 'summary', 'synopsis',
      ]),
      year: release.length >= 4 ? release.substring(0, 4) : release,
      rating: rating,
      embedUrl: embed,
      raw: Map<String, dynamic>.unmodifiable(source),
    );
  }

  bool get hasPoster => posterUrl.isNotEmpty;
  bool get canEmbed => _isAllowedEmbed(embedUrl);
}

enum CinemaMediaType { movie, series }

extension CinemaMediaTypeLabel on CinemaMediaType {
  String get label => this == CinemaMediaType.movie ? 'الأفلام' : 'المسلسلات';
  String get apiValue => this == CinemaMediaType.movie ? 'movie' : 'series';
}

class CinemaCatalogResult {
  const CinemaCatalogResult({
    required this.items,
    required this.page,
    required this.limit,
    this.totalPages,
  });

  final List<CinemaMediaItem> items;
  final int page;
  final int limit;
  final int? totalPages;

  bool get hasMore => totalPages != null
      ? page < totalPages!
      : items.length >= limit;

  factory CinemaCatalogResult.fromJson(
    dynamic json, {
    required CinemaMediaType type,
    required int page,
    required int limit,
  }) {
    final root = _unwrapMapOrEmpty(json);
    final list = _findItems(json);
    final items = list
        .whereType<Map>()
        .map((item) => CinemaMediaItem.fromJson(
              Map<String, dynamic>.from(item),
              type: type,
            ))
        .where((item) => item.id.isNotEmpty)
        .toList(growable: false);
    final pagesValue = _firstValue(root, const [
      'total_pages', 'totalPages', 'pages', 'last_page', 'lastPage',
    ]);
    return CinemaCatalogResult(
      items: items,
      page: page,
      limit: limit,
      totalPages: pagesValue is num
          ? pagesValue.toInt()
          : int.tryParse(pagesValue?.toString() ?? ''),
    );
  }
}

Map<String, dynamic> _unwrapMap(Map<String, dynamic> source) {
  dynamic current = source;
  for (var depth = 0; depth < 3; depth++) {
    if (current is Map<String, dynamic>) {
      final nested = current['item'] ?? current['movie'] ?? current['series'] ?? current['data'] ?? current['result'];
      if (nested is Map) {
        current = Map<String, dynamic>.from(nested);
        continue;
      }
    }
    break;
  }
  return current is Map<String, dynamic> ? current : source;
}

Map<String, dynamic> _unwrapMapOrEmpty(dynamic value) {
  if (value is Map) return _unwrapMap(Map<String, dynamic>.from(value));
  return const <String, dynamic>{};
}

List<dynamic> _findItems(dynamic value) {
  if (value is List) return value;
  if (value is! Map) return const [];
  final map = Map<String, dynamic>.from(value);
  for (final key in const ['items', 'results', 'movies', 'series', 'data', 'catalog']) {
    final candidate = map[key];
    if (candidate is List) return candidate;
    if (candidate is Map) {
      final nested = _findItems(candidate);
      if (nested.isNotEmpty) return nested;
    }
  }
  return const [];
}

String _firstText(
  Map<String, dynamic> source,
  List<String> keys, {
  String fallback = '',
}) {
  for (final key in keys) {
    final value = source[key];
    if (value == null) continue;
    final text = value.toString().trim();
    if (text.isNotEmpty && text.toLowerCase() != 'null') return text;
  }
  return fallback;
}

dynamic _firstValue(Map<String, dynamic> source, List<String> keys) {
  for (final key in keys) {
    if (source[key] != null) return source[key];
  }
  return null;
}

String _absoluteImageUrl(String value) {
  if (value.isEmpty) return '';
  final uri = Uri.tryParse(value);
  if (uri == null) return '';
  if (uri.scheme == 'https' && uri.host.isNotEmpty) return uri.toString();
  if (value.startsWith('/') && !value.startsWith('//')) {
    return Uri.https('media.cloudwavee.org', value).toString();
  }
  return '';
}

bool _isAllowedEmbed(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host.toLowerCase() == 'media.cloudwavee.org' &&
      uri.path.startsWith('/e/');
}
