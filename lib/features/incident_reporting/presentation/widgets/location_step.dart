import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

class LocationStep extends StatelessWidget {
  const LocationStep({
    super.key,
    required this.placeDescription,
    required this.onPlaceDescription,
  });

  final String placeDescription;
  final ValueChanged<String> onPlaceDescription;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        ScreenHeading(texts.placeHeading),
        const SizedBox(height: 16),
        InfoBand(
          icon: RescueIcons.noPosition,
          title: texts.placeNoPosition,
          body: texts.placeNoPositionNote,
          tone: RescueTone.warning,
        ),
        const SizedBox(height: 16),
        LabelledField(
          label: texts.placeLabel,
          field: TextFormField(
            initialValue: placeDescription,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            decoration: InputDecoration(
              hintText: texts.placeExample,
              helperText: texts.placeHelp,
            ),
            textInputAction: TextInputAction.newline,
            onChanged: onPlaceDescription,
          ),
        ),
      ],
    );
  }
}
