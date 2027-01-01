import 'public_records.dart';
import 'records_page.dart';

/// Up to where this phone knows the records.
class RecordsBookmark {
  const RecordsBookmark({
    required this.cursor,
    required this.fetchedAt,
    required this.isComplete,
  });

  final String cursor;

  /// On the clock of this phone.
  final DateTime fetchedAt;

  /// False while the server has more.
  final bool isComplete;
}

/// The records in the storage of this phone.
abstract interface class RecordsStock {
  /// Null before the first page, and after an update that knows more kinds.
  Future<RecordsBookmark?> bookmark();

  /// Stores the page with everything that follows from it, or nothing. Does
  /// nothing when something else was stored since the question, which began
  /// [after].
  Future<void> keepPage(RecordsPage page, {required String? after});

  Future<ServiceSettings> settings();

  Future<PublicRecords> load();
}
