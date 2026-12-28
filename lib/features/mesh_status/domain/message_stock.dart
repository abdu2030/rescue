/// A message on this phone, without what it says.
class StockItem {
  const StockItem({
    required this.keyId,
    required this.messageId,
    required this.payloadType,
    required this.schemaVersion,
    required this.bytes,
    required this.leavesAt,
  });

  /// The key that signed it. Together with [messageId] it names one message.
  final String keyId;
  final String messageId;
  final String payloadType;
  final String schemaVersion;

  /// The message with its payload.
  final int bytes;

  /// From when on it may go to another phone. Null when it must stay here.
  final DateTime? leavesAt;
}

/// The messages on this phone, its own and those of others.
abstract interface class MessageStock {
  /// The kinds of messages that this phone stores for others.
  Set<String> get takes;

  /// Everything that is here, the most important first.
  Future<List<StockItem>> load();

  /// Fires after [load] may have another answer.
  Stream<void> get changes;
}
