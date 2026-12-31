import 'package:flutter/widgets.dart';

import 'texts.dart';

/// Which texts about passing reports on are true. Reports leave a phone only
/// locked, and that needs the key of a coordination centre.
enum ReportTravel {
  /// There is no centre that could open them.
  staysHere,

  /// Phones nearby carry them, but this version knows no server. Only a test key
  /// can open them, so no rescue team gets them.
  nearbyInPractice,

  /// Over the internet too.
  inPractice,
  forReal;

  bool get works => this != staysHere;
  bool get isPractice => this == nearbyInPractice || this == inPractice;
  bool get usesInternet => this == inPractice || this == forReal;

  /// What can happen to a report that only this phone has.
  String queuedNote(RescueLocalizations texts) => switch (this) {
    staysHere => texts.stateQueuedNote,
    nearbyInPractice => texts.travelQueuedNote,
    inPractice || forReal => texts.onlineQueuedNote,
  };

  static ReportTravel of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReportTravelScope>()?.travel ??
      staysHere;
}

/// Tells all pages below it what this version of the app does.
class ReportTravelScope extends InheritedWidget {
  const ReportTravelScope({
    super.key,
    required this.travel,
    required super.child,
  });

  final ReportTravel travel;

  @override
  bool updateShouldNotify(ReportTravelScope old) => travel != old.travel;
}
