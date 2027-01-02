import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

/// The button that ends a page. It closes the page only after the phone stored
/// what the person said.
class SavePart extends StatefulWidget {
  const SavePart({super.key, required this.label, required this.onSave});

  final String label;

  /// Null while there is nothing to save. Throws when it was not stored.
  final Future<void> Function()? onSave;

  @override
  State<SavePart> createState() => _SavePartState();
}

class _SavePartState extends State<SavePart> {
  bool _isSaving = false;
  bool _hasFailed = false;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final onSave = widget.onSave;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RescueSpace.m,
      children: [
        if (_hasFailed)
          InfoBand(
            icon: RescueIcons.problem,
            tone: RescueTone.warning,
            title: texts.syncStorage,
            body: texts.syncStorageNote,
            isLive: true,
          ),
        FilledButton.icon(
          onPressed: onSave == null || _isSaving
              ? null
              : () => unawaited(_save(onSave)),
          icon: const Icon(RescueIcons.save),
          label: Text(widget.label),
        ),
      ],
    );
  }

  Future<void> _save(Future<void> Function() onSave) async {
    setState(() => _isSaving = true);
    try {
      await onSave();
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _hasFailed = true;
      });
    }
  }
}
