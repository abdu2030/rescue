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
  const EmergencyNumberList({required this.region, required this.numbers});

  final String region;
  final List<EmergencyNumber> numbers;
}
