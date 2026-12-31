import 'package:material_ui/material_ui.dart';

import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import 'password_field.dart';

/// Null when the person changed their mind.
Future<String?> askForPassword(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _AskAgain());

class _AskAgain extends StatefulWidget {
  const _AskAgain();

  @override
  State<_AskAgain> createState() => _AskAgainState();
}

class _AskAgainState extends State<_AskAgain> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _give() {
    if (_password.text.isNotEmpty) Navigator.pop(context, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return AlertDialog(
      scrollable: true,
      title: Text(texts.accountPasswordAgain),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: RescueSpace.m,
        children: [
          Text(texts.accountPasswordAgainNote),
          PasswordField(
            controller: _password,
            isNew: false,
            onSubmitted: _give,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(texts.accountBlockNot),
        ),
        FilledButton(onPressed: _give, child: Text(texts.accountBlockNow)),
      ],
    );
  }
}
