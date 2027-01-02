import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/identifiers/short_code.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/incident_change.dart';
import '../controllers/incidents_controller.dart';
import '../incident_texts.dart';

/// The emergencies on which this person works together with others. Those with
/// an open question are at the top.
class IncidentsScreen extends StatefulWidget {
  const IncidentsScreen({
    super.key,
    required this.controller,
    required this.onIncident,
  });

  final IncidentsController controller;
  final ValueChanged<SharedIncident> onIncident;

  @override
  State<IncidentsScreen> createState() => _IncidentsScreenState();
}

class _IncidentsScreenState extends State<IncidentsScreen> {
  IncidentsController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refresh());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => RescueDetailPage(
      title: context.texts.incidentsTitle,
      children: _controller.accountId == null
          ? const []
          : [_controller.maySee ? _list(context) : _expired(context)],
    ),
  );

  Widget _expired(BuildContext context) => InfoBand(
    icon: RescueIcons.expired,
    tone: RescueTone.warning,
    title: context.texts.offlineExpired,
    body: context.texts.offlineExpiredNote,
  );

  Widget _list(BuildContext context) {
    final texts = context.texts;
    final incidents = _controller.incidents;
    return SignRows(
      children: [
        for (final incident in incidents) _row(context, incident),
        if (incidents.isEmpty)
          SignRow(
            icon: RescueIcons.emergency,
            title: texts.incidentsNone,
            details: [
              _controller.leads
                  ? texts.incidentsNoneLeads
                  : texts.incidentsNoneNote,
            ],
          ),
      ],
    );
  }

  Widget _row(BuildContext context, SharedIncident incident) {
    final texts = context.texts;
    final picture = incident.picture;
    final type = picture.known(IncidentQuestion.incidentType);
    final open = picture.openQuestions.length;
    final last = picture.changes.lastOrNull;
    return SignRow(
      icon: questionIcon(IncidentQuestion.incidentType, type),
      tone: questionTone(IncidentQuestion.incidentType, type),
      title: type == null
          ? texts.incidentName
          : answerText(texts, IncidentQuestion.incidentType, type),
      code: shortCodeFor(incident.id),
      details: [
        if (picture.known(IncidentQuestion.place) case final place?)
          '$place'
        else
          ?incident.task?.place,
      ],
      state: open == 0
          ? null
          : SignState(
              texts.incidentOpenCount(open),
              icon: RescueIcons.merge,
              tone: RescueTone.warning,
            ),
      note: texts.taskFrom(
        incident.organisation.organisationName,
        timeText(
          context,
          last?.writtenAt ?? incident.task!.writtenAt,
          _controller.now,
        ),
      ),
      onTap: () => widget.onIncident(incident),
    );
  }
}
