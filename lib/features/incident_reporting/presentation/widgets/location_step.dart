import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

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
    return RescuePageScaffold(
      children: [
        const ScreenHeading('Where is it?'),
        const SizedBox(height: 16),
        const InfoBand(
          icon: RescueIcons.noPosition,
          title: 'The phone does not add its position',
          body:
              'This version cannot read it yet. Describe the place so that people can find it.',
          tone: RescueTone.warning,
        ),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: placeDescription,
          minLines: 2,
          maxLines: 4,
          maxLength: 300,
          decoration: const InputDecoration(
            labelText: 'Place or landmark',
            hintText: 'Example: Low crossing behind the school',
            helperText: 'Leave it empty if you do not know.',
          ),
          textInputAction: TextInputAction.newline,
          onChanged: onPlaceDescription,
        ),
      ],
    );
  }
}
