import 'package:material_ui/material_ui.dart';

import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';

/// Says that nothing was stored. A dialog, because a message on the page could
/// be outside the visible part.
Future<void> showFailure(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    icon: const Icon(RescueIcons.warning),
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.texts.ok),
      ),
    ],
  ),
);
