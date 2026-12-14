import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/pagination.dart';
import 'package:jawroam_app/core/network/api_response.dart';

void main() {
  group('Pagination', () {
    test('parses the API.md §1.5 example', () {
      final p = Pagination.fromJson({
        'page': 1,
        'per_page': 20,
        'total': 37,
        'has_more': true,
      });
      expect(
        p,
        const Pagination(page: 1, perPage: 20, total: 37, hasMore: true),
      );
      expect(p.nextPage, 2);
    });

    test('the last page has no next page', () {
      final p = Pagination.fromJson({
        'page': 2,
        'per_page': 20,
        'total': 37,
        'has_more': false,
      });
      expect(p.nextPage, isNull);
    });

    test('numbers sent as strings are accepted', () {
      final p = Pagination.fromJson({
        'page': '3',
        'per_page': '20',
        'total': '41',
        'has_more': false,
      });
      expect(p.page, 3);
      expect(p.total, 41);
    });

    test('a missing or invalid field throws', () {
      expect(
        () => Pagination.fromJson({'page': 1, 'per_page': 20, 'total': 37}),
        throwsFormatException,
      );
      expect(
        () => Pagination.fromJson({
          'page': 1,
          'per_page': 20,
          'total': 37,
          'has_more': 'yes',
        }),
        throwsFormatException,
      );
    });

    test('limits match API.md', () {
      expect(Pagination.maxPerPage, 50);
      expect(Pagination.defaultPerPage, 20);
    });
  });

  group('Paginated', () {
    test('parses a full paginated response through ApiResponse', () {
      final response = ApiResponse.parse({
        'status': true,
        'message': 'OK',
        'data': {
          'items': [
            {'id': 1},
            {'id': 2},
          ],
          'pagination': {
            'page': 1,
            'per_page': 2,
            'total': 3,
            'has_more': true,
          },
        },
      }, (data) => Paginated.fromJson(data, (item) => item['id'] as int));
      expect(response.data.items, [1, 2]);
      expect(response.data.pagination.hasMore, isTrue);
    });

    test('an empty list', () {
      final page = Paginated.fromJson({
        'items': [],
        'pagination': {
          'page': 1,
          'per_page': 20,
          'total': 0,
          'has_more': false,
        },
      }, (item) => item);
      expect(page.items, isEmpty);
      expect(page.pagination.total, 0);
    });

    test('missing items or pagination, or a non-object item, throws', () {
      const pagination = {
        'page': 1,
        'per_page': 20,
        'total': 1,
        'has_more': false,
      };
      expect(
        () => Paginated.fromJson({'pagination': pagination}, (i) => i),
        throwsFormatException,
      );
      expect(
        () => Paginated.fromJson({'items': []}, (i) => i),
        throwsFormatException,
      );
      expect(
        () => Paginated.fromJson({
          'items': [1],
          'pagination': pagination,
        }, (i) => i),
        throwsFormatException,
      );
    });
  });
}
