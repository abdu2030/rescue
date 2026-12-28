import 'dart:async';

import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/features/mesh_status/domain/message_stock.dart';

/// Messages that are only in memory. By default there are none, and this phone
/// takes none, as in the app of today.
class FakeMessageStock implements MessageStock {
  FakeMessageStock([List<StockItem> items = const []]) : items = [...items];

  final List<StockItem> items;

  /// Makes [load] fail.
  bool isBroken = false;
  int loads = 0;
  final _changes = StreamController<void>.broadcast();

  @override
  Set<String> takes = const {};

  void add(Iterable<StockItem> more) {
    items.addAll(more);
    _changes.add(null);
  }

  @override
  Future<List<StockItem>> load() async {
    loads++;
    if (isBroken) throw StateError('broken');
    return [...items];
  }

  @override
  Stream<void> get changes => _changes.stream;
}

/// May leave at once, unless told otherwise.
StockItem stockItem(
  String messageId, {
  String keyId = 'key',
  String payloadType = PayloadType.sosCreated,
  String schemaVersion = envelopeSchemaVersion,
  int bytes = 1500,
  DateTime? leavesAt,
  bool stays = false,
}) => StockItem(
  keyId: keyId,
  messageId: messageId,
  payloadType: payloadType,
  schemaVersion: schemaVersion,
  bytes: bytes,
  leavesAt: stays ? null : leavesAt ?? DateTime.utc(2026),
);
