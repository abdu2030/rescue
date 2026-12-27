import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:rescue_device/rescue_device.dart';

/// Keeps the phone dark and quiet while somebody hides.
///
/// It ends with the app, because a phone that stays dark looks broken.
class SilentMode extends ValueNotifier<bool> {
  SilentMode(this._device) : super(false);

  final RescueDevice _device;

  void turn({required bool on}) {
    value = on;
    unawaited(_device.setSilent(isSilent: on));
  }
}
