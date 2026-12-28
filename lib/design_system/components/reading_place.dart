import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

/// The order in which a screen reader reads the parts of a start page.
///
/// SOS comes first. From top to bottom it would be the 15th thing on Help, and
/// a blind person would need too long to reach it.
///
/// Flutter compares only parts that have a place, so every part next to the SOS
/// needs one.
class ReadingPlace extends StatelessWidget {
  const ReadingPlace(this.place, {super.key, required this.child});

  static const sos = 0.0;
  static const status = 1.0;
  static const page = 2.0;

  /// The bar at the bottom.
  static const places = 3.0;

  final double place;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(place),
    child: child,
  );
}
