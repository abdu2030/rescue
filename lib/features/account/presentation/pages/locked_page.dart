import 'package:material_ui/material_ui.dart';

import '../controllers/account_controller.dart';
import 'account_screen.dart';

/// A page with something that an organisation shares. While the account is
/// locked, the page for unlocking covers it. What somebody has typed stays.
class LockedPage extends StatelessWidget {
  const LockedPage({super.key, required this.account, required this.child});

  final AccountController account;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: account,
    builder: (context, _) {
      final isLocked = account.isLocked;
      return Stack(
        fit: StackFit.expand,
        children: [
          // Somebody who signed out leaves nothing behind.
          if (account.account != null)
            ExcludeFocus(
              excluding: isLocked,
              child: Visibility(
                visible: !isLocked,
                maintainState: true,
                child: child,
              ),
            ),
          if (isLocked || account.account == null)
            AccountScreen(controller: account),
        ],
      );
    },
  );
}
