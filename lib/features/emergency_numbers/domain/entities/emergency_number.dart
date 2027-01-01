enum EmergencyService { ambulance, fire, police }

class EmergencyNumber {
  const EmergencyNumber({
    required this.service,
    required this.number,
    required this.source,
    required this.isConfirmedByService,
    required this.checkedOn,
  });

  final EmergencyService service;
  final String number;

  /// Who published the number, as people can look it up.
  final String source;

  /// False when only others name the number.
  final bool isConfirmedByService;
  final DateTime checkedOn;
}

/// The numbers of one region. In another region they can be wrong.
class EmergencyNumberList {
  const EmergencyNumberList({
    required this.regionId,
    required this.region,
    required this.numbers,
  });

  final String regionId;
  final String region;

  /// At least one. The first one of each service is the one to call.
  final List<EmergencyNumber> numbers;

  List<EmergencyNumber> get toCall => [
    for (final service in EmergencyService.values)
      ?numbers.where((number) => number.service == service).firstOrNull,
  ];

  DateTime get checkedOn => numbers
      .map((number) => number.checkedOn)
      .reduce((a, b) => a.isAfter(b) ? a : b);

  /// The list of [published] for the same region, unless this one was checked on
  /// a later day.
  EmergencyNumberList orNewer(Iterable<EmergencyNumberList> published) =>
      published
          .where(
            (list) =>
                list.regionId == regionId &&
                !list.checkedOn.isBefore(checkedOn),
          )
          .firstOrNull ??
      this;
}
