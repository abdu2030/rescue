import '../domain/entities/emergency_number.dart';

final _checkedOn = DateTime.utc(2026, 12, 27);

/// Comes with the app, so that there are always numbers. The server can publish a
/// newer list for the same region.
///
/// Public sources name 990, 991 and 911 for the police. Most of the recent ones
/// say 991. See `docs/security/emergency-numbers.md` before changing a number.
final bundledEmergencyNumbers = EmergencyNumberList(
  regionId: 'region_addis_ababa',
  region: 'Addis Ababa',
  numbers: [
    EmergencyNumber(
      service: EmergencyService.ambulance,
      number: '907',
      source: 'Ethiopian Red Cross Society, redcrosseth.org',
      isConfirmedByService: true,
      checkedOn: _checkedOn,
    ),
    EmergencyNumber(
      service: EmergencyService.fire,
      number: '939',
      source: 'Fire and Disaster Risk Management Commission, addisfire.gov.et',
      isConfirmedByService: true,
      checkedOn: _checkedOn,
    ),
    EmergencyNumber(
      service: EmergencyService.police,
      number: '991',
      source: 'Governments of France and the United Kingdom',
      isConfirmedByService: false,
      checkedOn: _checkedOn,
    ),
  ],
);
