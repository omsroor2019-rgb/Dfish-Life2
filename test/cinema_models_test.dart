import 'package:flutter_test/flutter_test.dart';
import 'package:dfish_live/cinema/cinema_models.dart';

void main() {
  group('CinemaMediaItem', () {
    test('reads movie metadata and accepts only CloudWave HTTPS embed URLs', () {
      final movie = CinemaMediaItem.fromJson({
        'id': 354,
        'title': 'اختبار الفيلم',
        'poster_url': 'https://cdn.example.org/poster.jpg',
        'release_date': '2025-04-10',
        'vote_average': 8.1,
        'embed': 'https://media.cloudwavee.org/e/demo/movie/354',
      }, type: CinemaMediaType.movie);

      expect(movie.id, '354');
      expect(movie.title, 'اختبار الفيلم');
      expect(movie.year, '2025');
      expect(movie.rating, 8.1);
      expect(movie.canEmbed, isTrue);
    });

    test('rejects insecure or foreign embed links', () {
      final movie = CinemaMediaItem.fromJson({
        'id': 'x-1',
        'name': 'عنوان',
        'embed': 'http://media.cloudwavee.org/e/demo/movie/x-1',
      }, type: CinemaMediaType.movie);

      expect(movie.canEmbed, isFalse);
    });

    test('supports nested catalogue response envelopes', () {
      final result = CinemaCatalogResult.fromJson({
        'data': {
          'items': [
            {'id': 1, 'title': 'One'},
            {'id': 2, 'title': 'Two'},
          ],
          'total_pages': 3,
        },
      }, type: CinemaMediaType.series, page: 1, limit: 2);

      expect(result.items, hasLength(2));
      expect(result.items.first.type, CinemaMediaType.series);
      expect(result.hasMore, isTrue);
    });
  });
}
