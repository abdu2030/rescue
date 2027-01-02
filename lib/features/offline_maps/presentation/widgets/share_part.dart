import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/position/map_point.dart';
import '../../../../core/position/position.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/distance_text.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/point_text.dart';
import '../map_tools.dart';

/// Sends where the person said that they are. They have to mark it first, so
/// nobody sends the middle of the map by mistake.
class ShareHereButton extends StatelessWidget {
  const ShareHereButton(this.here, {super.key, required this.tools});

  final Position here;
  final MapTools tools;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    // They may have gone on since then, and the text may arrive later.
    final time = clockText(context, here.capturedAt, tools.controller.now);
    final name = here.isRough
        ? texts.mapSharedHereRoughly(
            time,
            distanceText(texts, here.accuracyMeters.toDouble(), roundsUp: true),
          )
        : texts.mapSharedHere(time);
    return OutlinedButton.icon(
      onPressed: () =>
          unawaited(tools.share(pointText(here.point, name: name))),
      icon: const Icon(RescueIcons.share),
      label: Text(texts.mapShareHere),
    );
  }
}

/// Sends a point as a text with any other app (MAP-008).
class SharePart extends StatelessWidget {
  const SharePart(
    this.point, {
    super.key,
    required this.tools,
    required this.label,
    this.name,
  });

  final MapPoint point;
  final MapTools tools;
  final String label;

  /// The first line of the text.
  final String? name;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: RescueSpace.s,
    children: [
      // To read them out over a telephone, or to hold and copy them.
      SelectionArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              numbersOf(point),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => unawaited(tools.share(pointText(point, name: name))),
        icon: const Icon(RescueIcons.share),
        label: Text(label),
      ),
      Text(context.texts.mapShareNote),
    ],
  );
}
