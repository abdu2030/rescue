import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../report_texts.dart';

class DetailsStep extends StatelessWidget {
  const DetailsStep({
    super.key,
    required this.description,
    required this.urgency,
    required this.people,
    required this.injured,
    required this.needs,
    required this.hazard,
    required this.reportedAtLabel,
    required this.visibilityPreference,
    required this.onDescription,
    required this.onUrgency,
    required this.onPeople,
    required this.onInjured,
    required this.onNeeds,
    required this.onHazard,
    required this.onRefreshTimestamp,
    required this.onVisibilityPreference,
  });

  final String description;
  final IncidentUrgency urgency;
  final int people;
  final bool injured;
  final bool needs;
  final bool hazard;
  final String reportedAtLabel;
  final IncidentVisibility visibilityPreference;
  final ValueChanged<String> onDescription;
  final ValueChanged<IncidentUrgency> onUrgency;
  final ValueChanged<int> onPeople;
  final ValueChanged<bool> onInjured;
  final ValueChanged<bool> onNeeds;
  final ValueChanged<bool> onHazard;
  final VoidCallback onRefreshTimestamp;
  final ValueChanged<IncidentVisibility> onVisibilityPreference;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        ScreenHeading(texts.detailsHeading),
        const SizedBox(height: 8),
        Text(texts.detailsIntro),
        const SizedBox(height: 16),
        LabelledField(
          label: texts.detailsDescription,
          field: TextFormField(
            initialValue: description,
            minLines: 3,
            maxLines: 5,
            maxLength: 2000,
            decoration: InputDecoration(hintText: texts.detailsExample),
            textInputAction: TextInputAction.newline,
            onChanged: onDescription,
          ),
        ),
        const SizedBox(height: 16),
        LabelledField(
          label: texts.detailsUrgency,
          field: DropdownButtonFormField<IncidentUrgency>(
            initialValue: urgency,
            isExpanded: true,
            items: [
              for (final urgency in IncidentUrgency.values)
                DropdownMenuItem(
                  value: urgency,
                  child: Text(urgencyText(texts, urgency)),
                ),
            ],
            onChanged: (value) {
              if (value != null) onUrgency(value);
            },
          ),
        ),
        const SizedBox(height: 16),
        Text(texts.peopleAffectedCount(people)),
        Slider(
          value: people.toDouble(),
          min: 1,
          max: 20,
          divisions: 19,
          label: '$people',
          onChanged: (value) => onPeople(value.round()),
        ),
        SwitchListTile(
          value: injured,
          title: Text(texts.injuredOrTrapped),
          onChanged: onInjured,
        ),
        SwitchListTile(
          value: needs,
          title: Text(texts.accessibilityNeeds),
          subtitle: Text(texts.accessibilityExamples),
          onChanged: onNeeds,
        ),
        SwitchListTile(
          value: hazard,
          title: Text(texts.immediateHazard),
          subtitle: Text(texts.hazardExamples),
          onChanged: onHazard,
        ),
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: Text(texts.detailsMore),
          subtitle: Text(texts.detailsMoreNote),
          children: [
            InfoBand(
              icon: RescueIcons.time,
              title: texts.detailsTime,
              body: texts.detailsTimeNote(reportedAtLabel),
              tone: RescueTone.info,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onRefreshTimestamp,
                icon: const Icon(RescueIcons.now),
                label: Text(texts.detailsNow),
              ),
            ),
            const SizedBox(height: 12),
            LabelledField(
              label: texts.visibilityLabel,
              field: DropdownButtonFormField<IncidentVisibility>(
                initialValue: visibilityPreference,
                isExpanded: true,
                items: [
                  for (final visibility in IncidentVisibility.values)
                    DropdownMenuItem(
                      value: visibility,
                      child: Text(visibilityChoice(texts, visibility)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onVisibilityPreference(value);
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ],
    );
  }
}
