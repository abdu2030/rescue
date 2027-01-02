/// A phone whose battery was empty can start with a date that lies years back,
/// and without a network nobody corrects it. No message is older than this app.
/// So an earlier date says only that nobody knows the time.
///
/// See "Wrong Clocks" in `docs/protocol/message-envelope-v1.md`. The server has
/// the same date in `message-envelope.ts`.
final earliestTime = DateTime.utc(2026);

/// Later than every clock shows, for what no date ends.
final noEnd = DateTime.utc(9999);

bool isUnknownTime(DateTime time) => time.isBefore(earliestTime);
