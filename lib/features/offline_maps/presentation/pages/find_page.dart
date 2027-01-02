import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/position/map_point.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/point_text.dart';
import '../map_tools.dart';
import 'point_page.dart';

/// Asks for a position and shows what is known about it. [text] is what somebody
/// sent.
Future<void> findPoint(MapTools tools, {String text = ''}) async {
  final point = await tools.open<MapPoint>(FindPage(text: text));
  if (point != null) await tools.open<void>(PointPage(point, tools: tools));
}

/// Reads a position from what somebody sent, without internet. It ends with the
/// [MapPoint].
class FindPage extends StatefulWidget {
  const FindPage({super.key, this.text = ''});

  /// What the field begins with.
  final String text;

  @override
  State<FindPage> createState() => _FindPageState();
}

class _FindPageState extends State<FindPage> {
  late final _typed = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final point = pointIn(_typed.text);
    return RescueDetailPage(
      title: texts.findTitle,
      children: [
        Text(texts.findNote),
        const SizedBox(height: RescueSpace.l),
        LabelledField(
          label: texts.findLabel,
          field: TextField(
            controller: _typed,
            minLines: 1,
            maxLines: 5,
            decoration: InputDecoration(
              helperText: texts.findExample,
              helperMaxLines: 3,
              errorText: _typed.text.trim().isNotEmpty && point == null
                  ? texts.findWrong
                  : null,
              errorMaxLines: 3,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: RescueSpace.l),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: point == null
                ? null
                : () => Navigator.pop(context, point),
            child: Text(texts.findUse),
          ),
        ),
      ],
    );
  }
}
