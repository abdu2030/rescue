import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../controllers/incident_report_controller.dart';

/// Where it is: a position, the person's own words, or both.
class PlaceStep extends StatelessWidget {
  const PlaceStep({super.key, required this.controller, required this.tools});

  final IncidentReportController controller;
  final PositionTools tools;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        ScreenHeading(texts.placeHeading),
        const SizedBox(height: RescueSpace.m),
        PositionPart(search: controller.search, tools: tools),
        const SizedBox(height: RescueSpace.edge),
        LabelledField(
          label: texts.placeLabel,
          field: TextFormField(
            initialValue: controller.draft.place.words,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            decoration: InputDecoration(hintText: texts.placeExample),
            textInputAction: TextInputAction.newline,
            onChanged: controller.describePlace,
          ),
        ),
        const SizedBox(height: RescueSpace.s),
        Text(texts.placeWordsNote),
      ],
    );
  }
}

/// What the person sees, in their own words.
class DescriptionStep extends StatelessWidget {
  const DescriptionStep({
    super.key,
    required this.description,
    required this.onDescription,
  });

  final String description;
  final ValueChanged<String> onDescription;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        ScreenHeading(texts.questionSee),
        const SizedBox(height: RescueSpace.edge),
        LabelledField(
          label: texts.detailsDescription,
          field: TextFormField(
            initialValue: description,
            minLines: 4,
            maxLines: 8,
            maxLength: 2000,
            decoration: InputDecoration(hintText: texts.detailsExample),
            textInputAction: TextInputAction.newline,
            onChanged: onDescription,
          ),
        ),
      ],
    );
  }
}
