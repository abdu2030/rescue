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
