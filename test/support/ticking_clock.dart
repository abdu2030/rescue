/// A clock that never shows the same time twice, like that of a phone. The one
/// of Windows often does, and then a test there misses some mistakes.
DateTime Function() tickingClock([DateTime Function() clock = DateTime.now]) {
  var last = clock();
  return () {
    final now = clock();
    return last = now.isAfter(last)
        ? now
        : last.add(const Duration(microseconds: 1));
  };
}
