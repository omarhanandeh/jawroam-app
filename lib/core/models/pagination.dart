// Paginated lists (API.md §1.5):
//
//   "data": { "items": [ ], "pagination": { "page": 1, "per_page": 20, "total": 37, "has_more": true } }

/// The `pagination` object.
class Pagination {
  const Pagination({
    required this.page,
    required this.perPage,
    required this.total,
    required this.hasMore,
  });

  /// Parses `pagination`. Numbers sent as strings are accepted. Throws
  /// [FormatException] when a field is missing or invalid.
  factory Pagination.fromJson(Map<String, dynamic> json) {
    final page = _asInt(json['page']);
    final perPage = _asInt(json['per_page']);
    final total = _asInt(json['total']);
    final hasMore = json['has_more'];
    if (page == null || perPage == null || total == null || hasMore is! bool) {
      throw FormatException('Invalid pagination: $json');
    }
    return Pagination(
      page: page,
      perPage: perPage,
      total: total,
      hasMore: hasMore,
    );
  }

  /// The largest `per_page` the server accepts.
  static const int maxPerPage = 50;

  /// The default `per_page`.
  static const int defaultPerPage = 20;

  final int page;
  final int perPage;
  final int total;

  /// Whether there's another page. The app loads more only while this is
  /// `true`.
  final bool hasMore;

  /// The page to request next, or `null` when there's none.
  int? get nextPage => hasMore ? page + 1 : null;

  @override
  bool operator ==(Object other) =>
      other is Pagination &&
      other.page == page &&
      other.perPage == perPage &&
      other.total == total &&
      other.hasMore == hasMore;

  @override
  int get hashCode => Object.hash(page, perPage, total, hasMore);

  @override
  String toString() =>
      'Pagination(page: $page, perPage: $perPage, total: $total, hasMore: $hasMore)';
}

/// One page of a list: `data.items` parsed with an item parser, and
/// `data.pagination`.
class Paginated<T> {
  const Paginated({required this.items, required this.pagination});

  /// Parses `data` of a paginated response. Throws [FormatException] when
  /// `items` isn't a list of objects or `pagination` is missing.
  factory Paginated.fromJson(
    Map<String, dynamic> data,
    T Function(Map<String, dynamic> item) parseItem,
  ) {
    final items = data['items'];
    final pagination = data['pagination'];
    if (items is! List || pagination is! Map) {
      throw FormatException('Invalid paginated data: $data');
    }
    return Paginated(
      items: [
        for (final item in items)
          if (item is Map)
            parseItem(Map<String, dynamic>.from(item))
          else
            throw FormatException('Invalid list item: $item'),
      ],
      pagination: Pagination.fromJson(Map<String, dynamic>.from(pagination)),
    );
  }

  final List<T> items;
  final Pagination pagination;
}

int? _asInt(Object? value) {
  return switch (value) {
    final int v => v,
    final double v when v == v.roundToDouble() => v.toInt(),
    final String v => int.tryParse(v),
    _ => null,
  };
}
