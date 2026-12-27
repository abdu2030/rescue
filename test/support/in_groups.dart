/// Handles a few items at the same time, because opening a database is slow.
Future<void> inGroups<T>(
  List<T> items,
  Future<void> Function(T item) handle,
) async {
  const size = 5;
  for (var start = 0; start < items.length; start += size) {
    await Future.wait(items.skip(start).take(size).map(handle));
  }
}
