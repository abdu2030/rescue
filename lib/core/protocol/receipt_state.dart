/// The one set of delivery states used in code, storage, and the protocol.
///
/// Everything after [queued] needs a receipt signed by whoever it speaks about.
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
    queued: {relayed, uploaded, expired, cancelled, rejected, failed},
    // Receipts can be lost on the way, so later ones may skip a state.
    relayed: {
      uploaded,
      received,
      acknowledged,
      expired,
      cancelled,
      rejected,
      failed,
    },
    uploaded: {received, acknowledged, expired, cancelled, rejected},
    received: {acknowledged, expired, cancelled, rejected},
    acknowledged: {verified, expired, cancelled},
    verified: {expired, cancelled},
    failed: {queued, expired, cancelled},
    expired: {},
    cancelled: {},
    rejected: {},
  };
}
