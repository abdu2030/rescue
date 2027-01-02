import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/plain_text.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/incident_change.dart';
import '../controllers/incidents_controller.dart';
import '../widgets/save_part.dart';

/// Words for everybody who works on the emergency.
class IncidentNotePage extends StatefulWidget {
  const IncidentNotePage({
    super.key,
    required this.controller,
    required this.incident,
  });

  final IncidentsController controller;
  final SharedIncident incident;

  @override
  State<IncidentNotePage> createState() => _IncidentNotePageState();
}

class _IncidentNotePageState extends State<IncidentNotePage> {
  String _note = '';

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescueDetailPage(
      title: texts.incidentAddNote,
      children: [
        Text(texts.noteReaders),
        const SizedBox(height: RescueSpace.l),
        LabelledField(
          label: texts.noteQuestion,
          field: TextField(
            minLines: 4,
            maxLines: 10,
            maxLength: IncidentChange.longestNote,
            keyboardType: TextInputType.multiline,
            onChanged: (typed) => setState(() => _note = plainText(typed)),
          ),
        ),
        const SizedBox(height: RescueSpace.l),
        SavePart(
          label: texts.noteSave,
          onSave: isPlainText(_note, most: IncidentChange.longestNote)
              ? () => widget.controller.say(widget.incident, note: _note)
              : null,
        ),
      ],
    );
  }
}
