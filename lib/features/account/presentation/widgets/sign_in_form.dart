import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/account_keeper.dart';
import '../controllers/account_controller.dart';
import 'password_field.dart';

class SignInForm extends StatefulWidget {
  const SignInForm({super.key, required this.controller, this.account});

  final AccountController controller;

  /// The one that is on this phone already. Only its password is missing.
  final PhoneAccount? account;

  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  static const _longestName = 40;

  final _code = TextEditingController();
  late final _email = TextEditingController(text: widget.account?.email);
  final _password = TextEditingController();
  late final _name = TextEditingController(text: widget.account?.label);
  bool _hasCode = false;
  bool _isIncomplete = false;

  bool get _isAgain => widget.account != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_name.text.isEmpty) _name.text = context.texts.accountPhoneDefault;
  }

  @override
  void dispose() {
    for (final field in [_code, _email, _password, _name]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    final fields = [if (_hasCode) _code, _email, _password, _name];
    final isIncomplete = fields.any((field) => field.text.trim().isEmpty);
    setState(() => _isIncomplete = isIncomplete);
    if (isIncomplete) return;
    FocusScope.of(context).unfocus();
    await widget.controller.signIn(
      email: _email.text.trim(),
      password: _password.text,
      label: _name.text.trim(),
      invitation: _hasCode ? _code.text.trim() : null,
    );
    // The invitation is used up, and only the password is needed now.
    if (mounted && (widget.controller.problem?.hasAccount ?? false)) {
      setState(() => _hasCode = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final isBusy = widget.controller.isBusy;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RescueSpace.m,
        children: [
          if (_isAgain)
            SectionTitle(texts.accountSignInNeeded)
          else
            Choices([
              Choice(
                texts.accountHasPassword,
                icon: RescueIcons.signIn,
                isSelected: !_hasCode,
                onTap: () => setState(() => _hasCode = false),
              ),
              Choice(
                texts.accountHasCode,
                icon: RescueIcons.identity,
                isSelected: _hasCode,
                onTap: () => setState(() => _hasCode = true),
              ),
            ]),
          if (_hasCode)
            LabelledField(
              label: texts.accountCode,
              field: TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(helperText: texts.accountCodeNote),
              ),
            ),
          if (!_isAgain)
            LabelledField(
              label: texts.accountEmail,
              field: TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  helperText: _hasCode ? texts.accountEmailNote : null,
                ),
              ),
            ),
          PasswordField(
            controller: _password,
            isNew: _hasCode,
            note: _hasCode ? texts.accountPasswordNote : null,
          ),
          if (!_isAgain)
            LabelledField(
              label: texts.accountPhoneName,
              field: TextField(
                controller: _name,
                maxLength: _longestName,
                decoration: InputDecoration(
                  helperText: texts.accountPhoneNameNote,
                ),
              ),
            ),
          if (_isIncomplete)
            Semantics(liveRegion: true, child: Text(texts.accountIncomplete)),
          FilledButton.icon(
            onPressed: isBusy ? null : _send,
            icon: const Icon(RescueIcons.signIn),
            label: Text(
              isBusy
                  ? texts.accountWorking
                  : _hasCode
                  ? texts.accountJoin
                  : texts.accountSignIn,
            ),
          ),
        ],
      ),
    );
  }
}
