import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue_device/device_reading.dart';

void main() {
  test('tells how much battery there is, without the number', () {
    for (final (percent, level) in [
      (100, SupplyLevel.enough),
      (20, SupplyLevel.enough),
      (19, SupplyLevel.low),
      (10, SupplyLevel.low),
      (9, SupplyLevel.critical),
      (0, SupplyLevel.critical),
      (null, null),
    ]) {
      expect(batteryLevelOf(DeviceReading(batteryPercent: percent)), level);
    }
    const charging = DeviceReading(batteryPercent: 3, isCharging: true);
    expect(batteryLevelOf(charging), SupplyLevel.enough);
  });

  test('tells how much space there is, without the number', () {
    for (final (bytes, level) in [
      (lowSpaceBytes, SupplyLevel.enough),
      (lowSpaceBytes - 1, SupplyLevel.low),
      (criticalSpaceBytes, SupplyLevel.low),
      (criticalSpaceBytes - 1, SupplyLevel.critical),
      (null, null),
    ]) {
      expect(spaceLevelOf(DeviceReading(freeBytes: bytes)), level);
    }
  });
}
