/// How much a phone may send through the mesh whose owner nobody has registered
/// (MESH-010). Every phone is one today.
abstract final class SenderQuota {
  /// An SOS is open until its sender ends it, or until it expires.
  static const openSos = 3;

  /// Over how many phones a message travels at most. Its writer can sign a higher
  /// limit, but no phone follows that.
  static const hops = 7;

  static const _day = Duration(hours: 24);
  static const reportsPerDay = 5;

  /// Of one sender, on one other phone. A report lives for three days.
  static const carriedReports = reportsPerDay * 3;

  /// The same, together with all answers, corrections, cancellations, and
  /// descriptions of files.
  static const carriedMessages = 100;

  /// Descriptions of photos and recordings of one sender, on one other phone. A
  /// report has up to 10.
  static const carriedFiles = 20;

  /// When a report that is written [now] may leave its phone. [earlier] are the
  /// times of the ones before it, the oldest first.
  static DateTime reportLeaves(List<DateTime> earlier, DateTime now) {
    final leaves = <DateTime>[];
    for (final (i, written) in [...earlier, now].indexed) {
      final turn = i < reportsPerDay
          ? written
          : leaves[i - reportsPerDay].add(_day);
      leaves.add(turn.isAfter(written) ? turn : written);
    }
    return leaves.last;
  }
}
