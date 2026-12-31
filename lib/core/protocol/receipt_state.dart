/// The one set of delivery states used in code, storage, and the protocol.
///
/// [relayed], [uploaded], [received], [acknowledged], [verified], and [rejected]
/// need a receipt signed by whoever they speak about. [expired] follows from the
/// clock and is not stored.
enum ReceiptState {
  draft,
  queued,
  relayed,
  uploaded,
  received,
  acknowledged,
  verified,
  expired,
  cancelled,
  rejected,
  failed;

  bool get isTerminal => _next[this]!.isEmpty;

  bool canBecome(ReceiptState next) => _next[this]!.contains(next);

  static const _next = <ReceiptState, Set<ReceiptState>>{
    draft: {queued},
    // Receipts can be lost on the way. Each one proves its own state, so a later
    // one may skip states.
    queued: {
      relayed,
      uploaded,
      received,
      acknowledged,
      verified,
      expired,
      cancelled,
      rejected,
      failed,
    },
    relayed: {
      uploaded,
      received,
      acknowledged,
      verified,
      expired,
      cancelled,
      rejected,
      failed,
    },
    uploaded: {received, acknowledged, verified, expired, cancelled, rejected},
    received: {acknowledged, verified, expired, cancelled, rejected},
    acknowledged: {verified, expired, cancelled, rejected},
    verified: {expired, cancelled},
    // The attempt may have worked although this phone did not notice it.
    failed: {
      queued,
      relayed,
      uploaded,
      received,
      acknowledged,
      verified,
      expired,
      cancelled,
      rejected,
    },
    expired: {},
    cancelled: {},
    rejected: {},
  };
}

/// Why an attempt to pass a message on did not work.
enum PassOnFailure {
  connectionLost,
  refusedByPhone,

  /// The server of the coordination centre may have it, but did not say so.
  noAnswerOfServer,
  refusedByServer,
}
