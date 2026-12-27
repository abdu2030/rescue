import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';

/// Where it is, in the person's own words.
class PlaceStep extends StatelessWidget {
  const PlaceStep({super.key, required this.place, required this.onPlace});

  final String place;
  final ValueChanged<String> onPlace;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        ScreenHeading(texts.placeHeading),
        const SizedBox(height: RescueSpace.edge),
        LabelledField(
          label: texts.placeLabel,
          field: TextFormField(
            initialValue: place,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            decoration: InputDecoration(hintText: texts.placeExample),
            textInputAction: TextInputAction.newline,
            onChanged: onPlace,
          ),
        ),
        const SizedBox(height: RescueSpace.s),
        Text(texts.placeNoPositionNote),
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
