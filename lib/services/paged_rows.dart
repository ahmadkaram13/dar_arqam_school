Future<List<T>> fetchPagedRows<T>(
  Future<List<T>> Function(int first, int last) fetch, {
  int pageSize = 100,
}) async {
  if (pageSize < 1) {
    throw ArgumentError.value(pageSize, 'pageSize');
  }

  final rows = <T>[];

  for (var first = 0; ; first += pageSize) {
    final page = await fetch(first, first + pageSize - 1);

    rows.addAll(page);

    if (page.length < pageSize) {
      return rows;
    }
  }
}
