import 'dart:convert';

import 'package:http/http.dart' as http;

import '../cinema/cinema_models.dart';

/// The app talks only to our own HTTPS proxy. The CloudWave API key must live
/// on the proxy server and must never be compiled into the Android APK.
class CinemaApi {
  CinemaApi._();

  static final CinemaApi instance = CinemaApi._();

  static const String proxyUrl = String.fromEnvironment('CLOUDWAVE_PROXY_URL');
  static const Duration _timeout = Duration(seconds: 22);
  final http.Client _client = http.Client();

  bool get isConfigured {
    final uri = Uri.tryParse(proxyUrl.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  Future<CinemaCatalogResult> catalog({
    required CinemaMediaType type,
    int page = 1,
    int limit = 24,
  }) async {
    final safePage = page < 1 ? 1 : page;
    final safeLimit = limit.clamp(1, 60);
    final json = await _get({
      'action': 'catalog',
      'type': type.apiValue,
      'page': '$safePage',
      'limit': '$safeLimit',
    });
    return CinemaCatalogResult.fromJson(
      json,
      type: type,
      page: safePage,
      limit: safeLimit,
    );
  }

  Future<List<CinemaMediaItem>> search(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];
    final json = await _get({'action': 'search', 'q': clean});
    final movieRows = _findNamedList(json, const ['movies', 'movie']);
    final seriesRows = _findNamedList(json, const ['series', 'tv', 'shows']);
    final movies = movieRows
        .whereType<Map>()
        .map((row) => CinemaMediaItem.fromJson(
              Map<String, dynamic>.from(row),
              type: CinemaMediaType.movie,
            ))
        .where((item) => item.id.isNotEmpty)
        .toList();
    final series = seriesRows
        .whereType<Map>()
        .map((row) => CinemaMediaItem.fromJson(
              Map<String, dynamic>.from(row),
              type: CinemaMediaType.series,
            ))
        .where((item) => item.id.isNotEmpty)
        .toList();
    if (movies.isNotEmpty || series.isNotEmpty) return [...movies, ...series];

    // Some API versions return one mixed `items` array with a media type field.
    final rows = _findNamedList(json, const ['items', 'results', 'data']);
    final mixed = <CinemaMediaItem>[];
    for (final row in rows.whereType<Map>()) {
      final value = Map<String, dynamic>.from(row);
      final rawType = (value['type'] ?? value['media_type'] ?? value['mediaType'] ?? '')
          .toString().toLowerCase();
      final type = rawType.contains('series') || rawType == 'tv'
          ? CinemaMediaType.series
          : CinemaMediaType.movie;
      final item = CinemaMediaItem.fromJson(value, type: type);
      if (item.id.isNotEmpty) mixed.add(item);
    }
    return mixed;
  }

  Future<Map<String, dynamic>> movieDetails(String id) =>
      _details('movie', id);

  Future<Map<String, dynamic>> seriesDetails(String id) =>
      _details('series', id);

  Future<Map<String, dynamic>> episodeDetails({
    required String seriesId,
    required int season,
    required int episode,
  }) async {
    if (season < 0 || episode < 1) {
      throw const CinemaApiException('رقم الموسم أو الحلقة غير صالح.');
    }
    return _get({
      'action': 'episode',
      'id': _validateId(seriesId),
      'season': '$season',
      'episode': '$episode',
    }).then(_asMap);
  }

  Future<Map<String, dynamic>> _details(String type, String id) async {
    return _get({'action': type, 'id': _validateId(id)}).then(_asMap);
  }

  Future<dynamic> _get(Map<String, String> parameters) async {
    if (!isConfigured) {
      throw const CinemaApiException(
        'ربط مكتبة السينما غير مكتمل. يلزم نشر الخادم الوسيط الآمن ثم ضبط CLOUDWAVE_PROXY_URL في GitHub Secrets.',
      );
    }
    final base = Uri.parse(proxyUrl.trim());
    final uri = base.replace(
      queryParameters: <String, String>{
        ...base.queryParameters,
        ...parameters,
      },
    );

    http.Response response;
    try {
      response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
    } on http.ClientException {
      throw const CinemaApiException('تعذر الاتصال بخادم مكتبة السينما.');
    } on FormatException {
      throw const CinemaApiException('رابط خادم مكتبة السينما غير صالح.');
    } catch (_) {
      throw const CinemaApiException('انتهت مهلة الاتصال بخادم مكتبة السينما.');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const CinemaApiException('استجابة خادم السينما ليست JSON صالحاً.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map
          ? (decoded['message'] ?? decoded['error'] ?? '').toString()
          : '';
      throw CinemaApiException(_friendlyError(response.statusCode, message));
    }
    return decoded;
  }

  List<dynamic> _findNamedList(dynamic value, List<String> keys) {
    if (value is! Map) return const [];
    final map = Map<String, dynamic>.from(value);
    for (final key in keys) {
      final candidate = map[key];
      if (candidate is List) return candidate;
    }
    for (final nestedKey in const ['data', 'result', 'results']) {
      final nested = map[nestedKey];
      if (nested is Map) {
        final rows = _findNamedList(nested, keys);
        if (rows.isNotEmpty) return rows;
      }
    }
    return const [];
  }

  Map<String, dynamic> _asMap(dynamic json) {
    if (json is Map) return Map<String, dynamic>.from(json);
    throw const CinemaApiException('صيغة تفاصيل العنوان غير متوقعة.');
  }

  String _validateId(String id) {
    final clean = id.trim();
    if (clean.isEmpty || clean.length > 80 ||
        !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(clean)) {
      throw const CinemaApiException('معرّف العنوان غير صالح.');
    }
    return clean;
  }

  String _friendlyError(int status, String message) {
    switch (status) {
      case 401:
        return 'مفتاح CloudWave غير صالح أو انتهت صلاحيته.';
      case 402:
        return 'باقة السينما غير مفعّلة أو انتهت صلاحيتها.';
      case 403:
        return 'حساب CloudWave موقوف. راجع الدعم.';
      case 404:
        return 'العنوان المطلوب غير موجود.';
      case 429:
        return 'وصلت الخدمة إلى حد الطلبات أو الحصة. حاول لاحقاً.';
      case 502:
      case 503:
        return 'خدمة CloudWave غير متاحة مؤقتاً.';
      default:
        return message.isNotEmpty
            ? 'تعذر تحميل بيانات السينما ($status): $message'
            : 'تعذر تحميل بيانات السينما. رمز الاستجابة: $status';
    }
  }
}

class CinemaApiException implements Exception {
  const CinemaApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
