import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/emergency_numbers/emergency_numbers.dart';

void main() {
  final list = bundledEmergencyNumbers;

  test('every service has one number, in the order of the screen', () {
    expect(
      list.numbers.map((number) => number.service),
      EmergencyService.values,
    );
  });

  test('says who published each number, and when it was checked', () {
    for (final number in list.numbers) {
      expect(number.number, matches(RegExp(r'^[0-9]{3}$')));
      expect(number.source, isNotEmpty);
      expect(number.checkedOn.isAfter(DateTime.utc(2026)), isTrue);
    }
  });

  group('a list of the server', () {
    EmergencyNumberList published(
      DateTime checkedOn, {
      String regionId = 'region_addis_ababa',
      List<EmergencyService> services = EmergencyService.values,
    }) => EmergencyNumberList(
      regionId: regionId,
      region: 'Published',
      numbers: [
        for (final service in services)
          EmergencyNumber(
            service: service,
            number: '123',
            source: 'A source',
            isConfirmedByService: true,
            checkedOn: checkedOn,
          ),
      ],
    );

    test('counts when it was not checked before the one in the app', () {
      final day = list.checkedOn;
      const one = Duration(days: 1);
      expect(list.orNewer([published(day.add(one))]).region, 'Published');
      expect(list.orNewer([published(day)]).region, 'Published');
      expect(list.orNewer([published(day.subtract(one))]), same(list));
      expect(list.orNewer(const []), same(list));
    });

    test('counts only for its region', () {
      final elsewhere = published(
        DateTime.utc(2030),
        regionId: 'region_dire_dawa',
      );
      expect(list.orNewer([elsewhere]), same(list));
    });

    test('has one number to call for each service, in the usual order', () {
      final many = published(
        DateTime.utc(2030),
        services: [
          EmergencyService.police,
          EmergencyService.police,
          EmergencyService.ambulance,
        ],
      );
      expect(many.toCall.map((it) => it.service), [
        EmergencyService.ambulance,
        EmergencyService.police,
      ]);
    });
  });

  test('does not claim that the police confirmed its number', () {
    expect(
      {
        for (final number in list.numbers)
          number.service: number.isConfirmedByService,
      },
      {
        EmergencyService.ambulance: true,
        EmergencyService.fire: true,
        EmergencyService.police: false,
      },
    );
  });
}
