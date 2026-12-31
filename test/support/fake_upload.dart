import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/gateway_batch.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/server_upload/server_upload.dart';

/// A server that is only in memory. It has everything that it took, and gives it
/// back as its receipt.
class FakeCoordinationServer implements CoordinationServer {
  final batches = <GatewayBatch>[];

  /// What it answers instead of receipts.
  ServerException? problem;

  /// Message ids that it does not take.
  final refuses = <String>{};

  /// Holds back every answer until it completes.
  Completer<void>? answering;
  bool isClosed = false;

  /// The message ids of each batch.
  List<List<String>> get asked => [
    for (final batch in batches)
      [for (final message in _messagesIn(batch)) message.envelope.messageId],
  ];

  static List<SignedMessage> _messagesIn(GatewayBatch batch) => batch
      .readAnswer({
        'type': 'gateway.answer.v1',
        'batchId': batch.id,
        'results': [
          for (final message in batch.messages)
            {'outcome': 'received', 'receipt': message},
        ],
      })
      .nonNulls
      .toList();

  @override
  Future<List<SignedMessage?>> handOver(GatewayBatch batch) async {
    batches.add(batch);
    await answering?.future;
    if (problem case final problem?) throw problem;
    return [
      for (final message in _messagesIn(batch))
        refuses.contains(message.envelope.messageId) ? null : message,
    ];
  }

  @override
  void close() => isClosed = true;
}

/// Reports that are only in memory.
class FakeUploadStock implements UploadStock {
  final items = <UploadItem>[];
  final _changes = StreamController<void>.broadcast(sync: true);
  final failures = <(String, PassOnFailure)>[];

  /// Makes [load] fail.
  bool isBroken = false;

  /// Message ids for which it finds no proof in what the server says.
  final doubts = <String>{};

  /// Message ids that it does not give.
  final keeps = <String>{};
  int loads = 0;

  void add(
    String messageId, {
    MessagePriority priority = MessagePriority.normal,
    DateTime? leavesAt,
  }) {
    final after = items.indexWhere(
      (item) => item.priority.index > priority.index,
    );
    items.insert(
      after < 0 ? items.length : after,
      UploadItem(
        keyId: 'key',
        messageId: messageId,
        priority: priority,
        leavesAt: leavesAt ?? DateTime.utc(2000),
      ),
    );
    _changes.add(null);
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<UploadItem>> load() async {
    loads++;
    if (isBroken) throw StateError('The storage is full.');
    return [...items];
  }

  @override
  Future<SignedMessage?> give(UploadItem item) async =>
      keeps.contains(item.messageId) ? null : _messageWith(item.messageId);

  static SignedMessage _messageWith(String messageId) {
    const path = 'docs/protocol/fixtures/sos-envelope.v1.1.json';
    final example = jsonDecode(File(path).readAsStringSync()) as Map;
    final envelope = example['envelope']! as Map<String, Object?>;
    return (
      envelope: MessageEnvelope.fromJson({...envelope, 'messageId': messageId}),
      payload: 'locked',
    );
  }

  @override
  Future<bool> wasReceived(SignedMessage message, SignedMessage receipt) async {
    final id = message.envelope.messageId;
    if (doubts.contains(id)) return false;
    if (receipt.envelope.messageId != id) throw StateError('mixed up');
    items.removeWhere((item) => item.messageId == id);
    _changes.add(null);
    return true;
  }

  @override
  Future<void> wasNotReceived(UploadItem item, PassOnFailure reason) async {
    failures.add((item.messageId, reason));
    _changes.add(null);
  }
}
