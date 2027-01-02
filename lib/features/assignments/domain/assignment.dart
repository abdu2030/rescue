/// What an organisation asks one of its members to do.
class Assignment {
  const Assignment({
    required this.id,
    required this.organisationId,
    this.regionId,
    this.incidentId,
    required this.title,
    required this.place,
    required this.writtenAt,
  });

  final String id;
  final String organisationId;

  /// Null when it is for the whole organisation.
  final String? regionId;

  /// The emergency that it belongs to, when it belongs to one.
  final String? incidentId;
  final String title;

  /// In the words of whoever wrote it.
  final String place;

  /// On the clock of the server.
  final DateTime writtenAt;
}
