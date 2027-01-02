import 'package:material_ui/material_ui.dart';

import '../../../../core/position/map_point.dart';
import '../../../../core/position/position.dart';
import '../../../../core/protocol/incident_payload.dart';
import '../../../../core/protocol/plain_text.dart';
import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/incident_change.dart';
import '../controllers/incidents_controller.dart';
import '../incident_texts.dart';
import '../widgets/save_part.dart';

typedef ChoosePoint = Future<Position?> Function(MapPoint? start);

/// One question about an emergency. The answer is a change of its own, and what
/// was said before stays.
class IncidentAnswerPage extends StatefulWidget {
  const IncidentAnswerPage({
    super.key,
    required this.controller,
    required this.incident,
    required this.question,
    required this.choosePoint,
  });

  final IncidentsController controller;

  /// As it was when the page opened.
  final SharedIncident incident;
  final IncidentQuestion question;
  final ChoosePoint choosePoint;

  @override
  State<IncidentAnswerPage> createState() => _IncidentAnswerPageState();
}

class _IncidentAnswerPageState extends State<IncidentAnswerPage> {
  late final Object? _known = widget.incident.picture.known(widget.question);

  /// Nothing is chosen while members say different things.
  late Object? _answer = _known;
  late final _typed = TextEditingController(
    text: _known == null || !_isTyped ? '' : '$_known',
  );

  IncidentQuestion get _question => widget.question;

  bool get _isOpen => widget.incident.picture.isOpen(_question);

  bool get _decides => _isOpen && widget.incident.mayDecide;

  bool get _isTyped => switch (_question) {
    IncidentQuestion.peopleAffected || IncidentQuestion.place => true,
    _ => false,
  };

  bool get _isPoint => _question == IncidentQuestion.position;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final answer = _answer;
    return RescueDetailPage(
      title: _decides ? texts.incidentDecide : texts.incidentAnswerToo,
      children: [
        ScreenHeading(questionText(texts, _question)),
        const SizedBox(height: RescueSpace.s),
        Text(
          _decides
              ? texts.answerNoteDecide
              : _isOpen
              ? texts.answerNoteDiffer
              : texts.answerNote,
        ),
        const SizedBox(height: RescueSpace.l),
        if (_isTyped || _isPoint) ...[
          if (_isOpen) ...[
            _given(context),
            const SizedBox(height: RescueSpace.l),
          ],
          if (_isPoint) _point(context) else _field(texts),
        ] else
          _choices(context),
        const SizedBox(height: RescueSpace.l),
        SavePart(
          label: _decides ? texts.answerDecide : texts.answerSave,
          onSave: answer == null || answer == _known
              ? null
              : () => widget.controller.say(
                  widget.incident,
                  answers: {_question: answer},
                ),
        ),
      ],
    );
  }

  DateTime get _now => widget.controller.now;

  Widget _choices(BuildContext context) => Choices([
    for (final value in switch (_question) {
      IncidentQuestion.incidentType => [
        for (final type in IncidentType.values) type.name,
      ],
      IncidentQuestion.urgency => [
        for (final urgency in IncidentUrgency.values) urgency.name,
      ],
      _ => const <Object>[true, false],
    })
      Choice(
        answerText(context, _question, value, _now),
        icon: _question == IncidentQuestion.incidentType
            ? questionIcon(_question, value)
            : null,
        tone: questionTone(_question, value),
        isSelected: value == _answer,
        onTap: () => setState(() => _answer = value),
      ),
  ]);

  /// What the members say, so that nobody has to write it again.
  Widget _given(BuildContext context) => Choices([
    for (final answer in widget.incident.picture.answersTo(_question))
      Choice(
        '${answerText(context, _question, answer.value, _now)}\n'
        '${writersText(context, answer, me: widget.controller.accountId, now: _now)}',
        isSelected: answer.value == _answer,
        onTap: () => setState(() {
          _answer = answer.value;
          if (_isTyped) _typed.text = '${answer.value}';
        }),
      ),
  ]);

  Widget _point(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: RescueSpace.m,
    children: [
      if (_answer case final answer?)
        Text(
          answerText(context, _question, answer, _now),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      OutlinedButton.icon(
        onPressed: _choosePoint,
        icon: const Icon(RescueIcons.map),
        label: Text(context.texts.answerChoosePoint),
      ),
    ],
  );

  Future<void> _choosePoint() async {
    final before = Position.read(_answer);
    final pin = await widget.choosePoint(before?.point);
    if (pin != null && mounted) setState(() => _answer = pin.toJson());
  }

  Widget _field(RescueLocalizations texts) {
    final isNumber = _question == IncidentQuestion.peopleAffected;
    return LabelledField(
      label: isNumber ? texts.answerPeople : texts.placeLabel,
      field: TextField(
        controller: _typed,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        maxLength: isNumber ? null : IncidentQuestion.longestPlace,
        decoration: InputDecoration(
          errorText: isNumber && _typed.text.isNotEmpty && _answer == null
              ? texts.answerPeopleWrong(IncidentQuestion.mostPeople)
              : null,
          errorMaxLines: 3,
        ),
        onChanged: (typed) => setState(() {
          final value = isNumber
              ? int.tryParse(typed.trim())
              : plainText(typed.replaceAll('\n', ' '));
          _answer = _question.accepts(value) ? value : null;
        }),
      ),
    );
  }
}
