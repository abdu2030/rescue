import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import 'rescue_app_bar.dart';

class RescuePageScaffold extends StatelessWidget {
  const RescuePageScaffold({super.key, this.band, required this.children});

  /// Goes from edge to edge above the rest, and moves with it.
  final Widget? band;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth >= 600
              ? RescueSpace.edge * 2
              : RescueSpace.edge;
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              if (band case final band?)
                MovingInk(child: OwnPlaces(child: band)),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  RescueSpace.edge,
                  horizontal,
                  RescueSpace.l,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: MovingInk(
                      child: OwnPlaces(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: children,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Gives each text in [child] its own place for a screen reader.
///
/// Otherwise text that is not part of a row or a button belongs to the whole
/// page. It is then read before everything else, also when it stands at the end.
class OwnPlaces extends StatelessWidget {
  const OwnPlaces({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, explicitChildNodes: true, child: child);
}

/// Keeps lines and grounds that are drawn with [Ink] with their words.
///
/// They are drawn by the next [Material] above them. If that one is outside of
/// what scrolls, they stay behind when the page is pulled past its end.
class MovingInk extends StatelessWidget {
  const MovingInk({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Material(type: MaterialType.transparency, child: child);
}

class RescueDetailPage extends StatelessWidget {
  const RescueDetailPage({
    super.key,
    required this.title,
    this.titleSemantics,
    this.band,
    required this.children,
  });

  final String title;

  /// How a screen reader says the title.
  final String? titleSemantics;
  final Widget? band;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: RescueAppBar(title, semanticsLabel: titleSemantics),
      body: RescuePageScaffold(band: band, children: children),
    );
  }
}
