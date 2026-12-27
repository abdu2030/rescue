/// How long a report may travel before phones stop passing it on.
const incidentLifetime = Duration(hours: 72);

/// Why the sender withdrew an incident that other phones may already have.
enum CancellationReason { mistake, noLongerNeeded, duplicate }

/// The place in the person's own words. The phone never fills in a position that
/// it did not measure.
Map<String, Object?> describedLocation(String place) {
  final words = place.trim();
  return words.isEmpty
      ? const {'source': 'unknown'}
      : {'source': 'reporterDescription', 'description': words};
}
