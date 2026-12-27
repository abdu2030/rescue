import 'package:flutter/widgets.dart';

import 'rescue_localizations.dart';

export 'rescue_localizations.dart';

extension RescueTexts on BuildContext {
  /// Every text of the app, in the language of the phone.
  RescueLocalizations get texts => RescueLocalizations.of(this);
}
