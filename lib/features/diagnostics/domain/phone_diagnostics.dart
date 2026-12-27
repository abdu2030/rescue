import 'package:rescue_device/device_reading.dart';

import 'entities/phone_status.dart';

abstract interface class PhoneDiagnostics {
  /// Never throws. What cannot be measured is null in the result.
  Future<PhoneStatus> read();

  /// Fires after something was stored or deleted that [read] counts, and never
  /// because of [read] itself. Needs a storage that works.
  Stream<void> get changes;

  /// Returns false when this phone has no such page.
  Future<bool> openSettings(SettingsPage page);

  /// Lets the person choose an app for [text]. Returns false when there is none.
  Future<bool> share(String text);

  /// Stores [text] where the person chooses. Returns false when they cancel.
  Future<bool> saveFile(String text);
}
