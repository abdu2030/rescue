import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/fake_sync.dart';
import '../support/screen_picture.dart';
import '../support/updates_page.dart';

/// Pages for people who help an organisation. New pictures:
/// `flutter test test/pictures --update-goldens`.
void main() {
  Future<UpdatesOnPhone> open({bool hasTwo = false}) async {
    final page = await UpdatesOnPhone.open();
    addTearDown(page.close);
    if (hasTwo) page.phone.server.roles['org_water'] = 'volunteer';
    await (await page.phone.keeper()).renew();
    return page;
  }

  testWidgets('up to date', (tester) async {
    final page = await open(hasTwo: true);
    await page.storage.say();
    page.server.at = DateTime(2026, 8, 5, 12).toUtc();
    await page.sync.workOnce();
    page.phone.now = DateTime(2026, 8, 5, 12, 3);
    await takePictures(tester, 'updates_done', page.screen);
  });

  testWidgets('tasks', (tester) async {
    final page = await open();
    page.server.pages['org_fire'] = [
      syncPage(
        'one',
        changes: [
          await assigned(
            'acc_abeba',
            writtenAt: DateTime(2026, 8, 5, 11, 40).toUtc(),
          ),
          await assigned(
            'acc_abeba',
            number: '2',
            writtenAt: DateTime(2026, 8, 5, 9, 5).toUtc(),
            content: {
              'title': 'Bring drinking water to the school',
              'place': 'School of Bole, the gate at the market',
            },
          ),
        ],
      ),
    ];
    await page.sync.updateNow();
    await takePictures(tester, 'updates_tasks', page.screen);
  });

  testWidgets('only on this phone', (tester) async {
    final page = await open();
    page.internet = InternetAccess.none;
    await page.storage.say();
    await page.sync.updateNow();
    await takePictures(tester, 'updates_only_here', page.screen);
  });

  testWidgets('a silent server', (tester) async {
    final page = await open();
    await page.storage.say();
    page.server.problems.addAll([
      for (var i = 0; i < 4; i++)
        const AccountException(AccountProblem.noAnswer),
    ]);
    for (var i = 0; i < 4; i++) {
      await page.sync.updateNow();
    }
    await takePictures(tester, 'updates_problem', page.screen);
  });

  testWidgets('not taken', (tester) async {
    final page = await open();
    page.server.refuses[await page.storage.say()] = CommandRefusal.notAllowed;
    await page.sync.updateNow();
    await takePictures(tester, 'updates_refused', page.screen);
  });

  testWidgets('how long', (tester) async {
    final page = await open();
    await takePictures(
      tester,
      'updates_how_long',
      page.screen,
      act: () async {
        // Below "Update now" and above the choice about mobile data.
        final button = find.byType(OutlinedButton).first;
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
      },
    );
  });
}
