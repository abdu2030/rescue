import 'package:rescue_device/device_reading.dart';

/// Below this, photos and videos may soon be refused.
const lowSpaceBytes = 500 * 1024 * 1024;

/// Below this, no photo or video is added any more.
const criticalSpaceBytes = 200 * 1024 * 1024;

/// Below this, a phone should no longer pass photos and videos on.
const lowBatteryPercent = 20;

/// Below this, only SOS, alerts, and receipts are worth the battery.
const criticalBatteryPercent = 10;

/// How much battery or space a phone has, without the number.
enum SupplyLevel { critical, low, enough }

/// Null when the phone does not say.
SupplyLevel? batteryLevelOf(DeviceReading device) {
  if (device.isCharging ?? false) return SupplyLevel.enough;
  return _level(
    device.batteryPercent,
    low: lowBatteryPercent,
    critical: criticalBatteryPercent,
  );
}

/// Null when the phone does not say.
SupplyLevel? spaceLevelOf(DeviceReading device) =>
    _level(device.freeBytes, low: lowSpaceBytes, critical: criticalSpaceBytes);

SupplyLevel? _level(int? value, {required int low, required int critical}) {
  if (value == null) return null;
  if (value < critical) return SupplyLevel.critical;
  return value < low ? SupplyLevel.low : SupplyLevel.enough;
}
