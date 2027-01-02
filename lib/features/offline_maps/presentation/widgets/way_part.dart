import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../../core/position/map_point.dart';
import '../../../../core/position/position.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../map_tools.dart';
import '../place_texts.dart';
import 'mark_button.dart';

/// Distance and direction to a point, without internet (MAP-008).
class WayPart extends StatelessWidget {
  const WayPart(this.point, {super.key, required this.tools});

  final MapPoint point;
  final MapTools tools;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final here = tools.controller.here;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(texts.mapWayTitle),
        if (here == null) ...[
          Text(texts.mapWayUnknown),
          const SizedBox(height: RescueSpace.s),
          MarkButton(tools: tools),
        ] else if (here.isAt(point) || here.isTooRoughFor(point)) ...[
          Text(
            wayText(texts, here, point)!,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: RescueSpace.xs),
          if (here.isTooRoughFor(point)) Text(texts.mapWayRoughNote),
          HereLine(here, now: tools.controller.now),
          const SizedBox(height: RescueSpace.s),
          MarkButton(tools: tools),
        ] else ...[
          _Arrow(here: here, point: point, headingAt: tools.headingAt),
          const SizedBox(height: RescueSpace.s),
          Text(texts.mapWayNote),
          const SizedBox(height: RescueSpace.s),
          HereLine(here, now: tools.controller.now),
          const SizedBox(height: RescueSpace.s),
          MarkButton(tools: tools),
        ],
      ],
    );
  }
}

/// Points to the place while the app is visible. Without a compass it points as
/// on a map, with north at the top.
class _Arrow extends StatefulWidget {
  const _Arrow({
    required this.here,
    required this.point,
    required this.headingAt,
  });

  final Position here;
  final MapPoint point;
  final Stream<Heading> Function(MapPoint at) headingAt;

  @override
  State<_Arrow> createState() => _ArrowState();
}

class _ArrowState extends State<_Arrow> {
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<Heading>? _compass;
  Heading? _heading;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _start, onHide: _stop);
    _start();
  }

  @override
  void didUpdateWidget(_Arrow old) {
    super.didUpdateWidget(old);
    if (widget.here.point == old.here.point) return;
    _stop();
    _start();
  }

  void _start() => _compass ??= widget
      .headingAt(widget.here.point)
      .listen(
        (heading) => setState(() => _heading = heading),
        // The words about the direction stay.
        onError: (_) => _forget(),
        onDone: _forget,
      );

  void _forget() => setState(() => _heading = null);

  void _stop() {
    unawaited(_compass?.cancel());
    _compass = null;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final theme = Theme.of(context);
    final heading = _heading;
    final direction = widget.here.point.directionTo(widget.point);
    final turn = (direction - (heading?.degrees ?? 0)) % 360;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: RescueSpace.edge,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Transform.rotate(
              angle: turn * pi / 180,
              child: Icon(
                RescueIcons.arrow,
                size: 44,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: RescueSpace.xs,
            children: [
              Text(
                wayText(texts, widget.here, widget.point)!,
                style: theme.textTheme.titleLarge,
              ),
              if (heading == null)
                Text(texts.compassNorth)
              else ...[
                // Somebody who cannot see the arrow turns until it is right.
                Semantics(
                  liveRegion: true,
                  child: Text(
                    texts.compassTurn(_sideOf(turn)),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(heading.isExact ? texts.compassHow : texts.compassWeak),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static String _sideOf(double turn) => switch (turn) {
    < 25 || >= 335 => 'ahead',
    < 135 => 'right',
    >= 225 => 'left',
    _ => 'behind',
  };
}
