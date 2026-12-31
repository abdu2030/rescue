import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';

/// Hidden, because somebody may look over the shoulder. Shown on request,
/// because long passwords are hard to type unseen.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.isNew,
    this.note,
    this.onSubmitted,
  });

  final TextEditingController controller;

  /// The phone may offer to make one up.
  final bool isNew;
  final String? note;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _isShown = false;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return LabelledField(
      label: texts.accountPassword,
      field: TextField(
        controller: widget.controller,
        obscureText: !_isShown,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: [
          widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
        ],
        onSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          helperText: widget.note,
          suffixIcon: IconButton(
            onPressed: () => setState(() => _isShown = !_isShown),
            tooltip: _isShown
                ? texts.accountHidePassword
                : texts.accountShowPassword,
            icon: Icon(_isShown ? RescueIcons.hidden : RescueIcons.seen),
          ),
        ),
      ),
    );
  }
}
