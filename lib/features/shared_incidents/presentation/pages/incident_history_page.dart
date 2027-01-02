import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/incident_change.dart';
import '../controllers/incidents_controller.dart';
import '../incident_texts.dart';

/// Every change by every member, the latest first. Nothing is ever taken out.
class IncidentHistoryPage extends StatelessWidget {
  const IncidentHistoryPage({
    super.key,
    required this.controller,
    required this.organisationId,
    required this.incidentId,
  });

  final IncidentsController controller;
  final String organisationId;
  final String incidentId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final incident = controller.incident(organisationId, incidentId);
      final changes = incident?.picture.changes ?? const <SaidChange>[];
      return RescueDetailPage(
        title: context.texts.incidentAll,
        children: [
          SignRows(
            children: [
              for (final said in changes.reversed)
                SaidRow(
                  said,
                  controller: controller,
                  lines: changeLines(context, said.content, controller.now),
                ),
              if (changes.isEmpty)
                SignRow(
                  icon: RescueIcons.text,
                  title: context.texts.incidentNobody,
                ),
            ],
          ),
        ],
      );
    },
  );
}

/// What one member said at one time.
class SaidRow extends StatelessWidget {
  const SaidRow(
    this.said, {
    super.key,
    required this.controller,
    required this.lines,
  });

  final SaidChange said;
  final IncidentsController controller;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final SaidChange(:content, :isConfirmed) = said;
    return SignRow(
      icon: content.isDecision
          ? RescueIcons.verified
          : content.answers.isEmpty
          ? RescueIcons.text
          : RescueIcons.person,
      title: memberText(texts, content.accountId, me: controller.accountId),
      details: [if (content.isDecision) texts.incidentDecision, ...lines],
      state: isConfirmed ? null : notConfirmed(texts),
      note: timeText(context, said.writtenAt, controller.now),
    );
  }
}

/// Only this phone is sure to have it.
SignState notConfirmed(RescueLocalizations texts) =>
    SignState(texts.commandOpen, icon: RescueIcons.time, tone: RescueTone.info);
