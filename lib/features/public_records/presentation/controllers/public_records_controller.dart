import 'package:flutter/foundation.dart';

import '../../domain/public_records.dart';
import '../../domain/records_stock.dart';

/// What the pages show of what the server tells everybody.
class PublicRecordsController extends ChangeNotifier {
  PublicRecordsController(this._openStock);

  final Future<RecordsStock> Function() _openStock;
  bool _isDisposed = false;

  PublicRecords get records => _records;
  PublicRecords _records = const PublicRecords();

  /// Reads everything again. It may have changed in the background.
  Future<void> refresh() async {
    try {
      _records = await (await _openStock()).load();
    } on Object {
      // The page for checking the phone says that the storage does not open.
      return;
    }
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
