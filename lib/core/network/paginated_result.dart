/// Shared cursor-paginated response wrapper matching `{ "items": [...], "next_cursor": ... }`.
class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    this.nextCursor,
  });

  final List<T> items;
  final String? nextCursor;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  factory PaginatedResult.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> itemJson) itemBuilder, {
    String itemsKey = 'items',
  }) {
    final rawItems = json[itemsKey] as List<dynamic>? ?? const <dynamic>[];
    return PaginatedResult<T>(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(itemBuilder)
          .toList(growable: false),
      nextCursor: json['next_cursor'] as String?,
    );
  }
}
