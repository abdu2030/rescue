import 'package:flutter/widgets.dart';

/// Which texts about passing reports on are true. Reports leave a phone only
/// locked, and that needs the key of a coordination centre.
enum ReportTravel {
  /// There is no centre that could open them.
  staysHere,

  /// Only a test key can open them, so no rescue team gets them.
  inPractice,
  forReal;

  bool get works => this != staysHere;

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
