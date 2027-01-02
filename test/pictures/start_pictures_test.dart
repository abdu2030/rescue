import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app_settings.dart';
import 'package:rescue/app/foundation/foundation_status.dart';
import 'package:rescue/app/router/rescue_shell.dart';
import 'package:rescue/app/silent_mode.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/design_system/components/choices.dart';
import 'package:rescue/design_system/components/key_side.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/alerts/alerts.dart';
import 'package:rescue/features/delivery_tracking/delivery_tracking.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue/features/emergency_numbers/emergency_numbers.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue/features/public_records/public_records.dart';
import 'package:rescue_device/rescue_device.dart';

import '../support/account_page.dart';
import '../support/evidence_fakes.dart';
import '../support/fake_mesh_transport.dart';
import '../support/fake_phone_diagnostics.dart';
import '../support/fake_positions.dart';
import '../support/fake_records.dart';
import '../support/guest_app.dart';
import '../support/memory_secure_store.dart';
import '../support/nearby_controller.dart';
import '../support/public_alerts.dart';
import '../support/screen_picture.dart';
import '../support/tracking_fakes.dart';

/// Every screen that somebody outside development can see is in one of the files
/// of this folder, in every style. They are several files, so that they run at
/// the same time.
///
/// After a wanted change, look at the new pictures and store them with
/// `flutter test test/pictures --update-goldens`.
void main() {
  Widget shell({
    StoredStatus? stored = emptyStorage,
    bool hasSos = false,
    PublicRecordsController? records,
  }) {
    final status = phoneStatus(
      device: const DeviceReading(internet: InternetAccess.none),
      stored: stored,
    );
    return RescueShell(
      foundationStatusController: FoundationStatusController()
        ..showPhone(status),
      phoneStatus: PhoneStatusController(FakePhoneDiagnostics(status)),
      services: guestServices(hasSos: hasSos),
      silentMode: SilentMode(const RescueDevice()),
      showsExamples: false,
      settings: AppSettings(MemorySecureStore()),
      nearby: lookNearby(FakeMeshTransport()),
      uploads: null,
      records: records,
      maps: null,
      map: MapController(readMaps: () async => const []),
      positions: noPosition.finder,
      account: null,
      updates: null,
      incidents: null,
    );
  }

  group('start', () {
    testWidgets('home', (tester) => takePictures(tester, 'home', shell));

    testWidgets(
      'home without storage',
      (tester) =>
          takePictures(tester, 'home_cannot_save', () => shell(stored: null)),
    );

    testWidgets(
      'home with an active SOS',
      (tester) =>
          takePictures(tester, 'home_active_sos', () => shell(hasSos: true)),
    );

    testWidgets('home with alerts', (tester) async {
      final now = DateTime.now();
      PublicAlert alert(String title, {required bool isPractice}) => floodAlert(
        now,
        title: title,
        isPractice: isPractice,
        // The page shows it, so it is not a time that depends on the test.
        endsAt: DateTime(2100),
      );
      Future<void> take(String name, {required bool isPractice}) async {
        final records = PublicRecordsController(
          () async => KnownRecords(
            PublicRecords(
              alerts: [
                for (final title in ['Flood warning', 'Flood watch', 'Third'])
                  alert(title, isPractice: isPractice),
              ],
            ),
          ),
        );
        addTearDown(records.dispose);
        await records.refresh();
        await takePictures(tester, name, () => shell(records: records));
      }

      await take('home_alert', isPractice: false);
      await take('home_alert_practice', isPractice: true);
    });

    testWidgets(
      'home after one tap on the field',
      (tester) => takePictures(
        tester,
        'home_tapped',
        shell,
        act: () => tester.tap(find.byType(SosField)),
      ),
    );

    testWidgets(
      'home while somebody holds the field',
      (tester) => takePictures(
        tester,
        'home_holding',
        shell,
        held: find.byType(SosField),
      ),
    );

    testWidgets(
      'safety while somebody holds the key',
      (tester) => takePictures(
        tester,
        'safety_holding',
        shell,
        act: () => tester.tap(find.byType(NavigationDestination).last),
        held: find.byType(SosKey),
      ),
    );

    testWidgets(
      'safety',
      (tester) => takePictures(
        tester,
        'safety',
        shell,
        act: () => tester.tap(find.byType(NavigationDestination).last),
      ),
    );

    testWidgets(
      'safety with the key for the left hand',
      (tester) => takePictures(
        tester,
        'safety_left_hand',
        () => KeySide(isLeft: true, child: shell()),
        act: () => tester.tap(find.byType(NavigationDestination).last),
      ),
    );

    testWidgets(
      'emergency numbers',
      (tester) => takePictures(
        tester,
        'emergency_numbers',
        () => EmergencyNumbersPage(list: bundledEmergencyNumbers),
      ),
    );
  });

  testWidgets(
    'question behind the SOS key',
    (tester) => takePictures(
      tester,
      'sos_question',
      shell,
      act: () async {
        await tester.tap(find.byType(NavigationDestination).last);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(SosKey));
      },
    ),
  );

  group('SOS', () {
    // Local time, so that the pictures are the same in every time zone.
    final now = DateTime(2026, 8, 7, 14, 18);
    DateTime ago(int minutes) => now.subtract(Duration(minutes: minutes));

    Widget sos(
      FutureOr<SosOutbox?> outbox, {
      bool isSilent = false,
      List<TrackedIncident> tracked = const [],
      FakePositionReader? reader,
      PositionChoice choice = PositionChoice.exact,
    }) => SosScreen(
      follow: followIn(FakeIncidentTracking(tracked), now: now),
      openServices: () async => IncidentReportingServices(
        drafts: FakeDraftStore(),
        sos: await outbox,
      ),
      callRow: CallRow(
        list: bundledEmergencyNumbers,
        openDialer: (_) async => true,
        onAbout: () {},
      ),
      isSilent: isSilent,
      onSilent: (_) {},
      position: positionTools(
        reader ?? FakePositionReader(last: [measured()]),
        clock: () => now,
      ),
      readPositionChoice: () async => choice,
    );

    /// Answers the first questions with their last answer.
    Future<void> answer(WidgetTester tester, int count) async {
      for (var i = 0; i < count; i++) {
        final last = find
            .descendant(
              of: find.byType(Choices, skipOffstage: false),
              matching: find.byType(OutlinedButton, skipOffstage: false),
              skipOffstage: false,
            )
            .last;
        await tester.ensureVisible(last);
        await tester.pump();
        await tester.tap(last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      }
    }

    testWidgets(
      'saving',
      (tester) => takePictures(
        tester,
        'sos_saving',
        () => sos(Completer<SosOutbox?>().future),
      ),
    );

    for (var count = 0; count < 4; count++) {
      testWidgets(
        'question ${count + 1}',
        (tester) => takePictures(
          tester,
          'sos_question_${count + 1}',
          () => sos(FakeSosOutbox()),
          act: () => answer(tester, count),
        ),
      );
    }

    testWidgets(
      'without the permission for the position',
      (tester) => takePictures(
        tester,
        'sos_position_ask',
        () => sos(
          FakeSosOutbox(),
          reader: FakePositionReader(access: PositionAccess.needsPermission),
        ),
      ),
    );

    testWidgets(
      'without a position',
      (tester) => takePictures(
        tester,
        'sos_position_none',
        () => sos(FakeSosOutbox(), choice: PositionChoice.none),
        act: () => answer(tester, 4),
      ),
    );

    testWidgets(
      'active, with all answers',
      (tester) => takePictures(
        tester,
        'sos_active',
        () => sos(FakeSosOutbox()),
        act: () async {
          await answer(tester, 4);
          await tester.pump(const Duration(seconds: 11));
        },
      ),
    );

    testWidgets(
      'active, and the centre has it',
      (tester) => takePictures(
        tester,
        'sos_active_received',
        () => sos(
          FakeSosOutbox(),
          tracked: [
            trackedSos(
              incidentId: 'inc_sos_1',
              updates: [
                trackedUpdate(
                  savedAt: ago(14),
                  state: ReceiptState.received,
                  receipts: [
                    (ReceiptState.relayed, ago(13)),
                    (ReceiptState.relayed, ago(11)),
                    (ReceiptState.uploaded, ago(5)),
                    (ReceiptState.received, ago(4)),
                  ],
                ),
              ],
            ),
          ],
        ),
        act: () async {
          await answer(tester, 4);
          await tester.pump(const Duration(seconds: 11));
        },
      ),
    );

    testWidgets(
      'silent, with an answer that was not saved',
      (tester) => takePictures(
        tester,
        'sos_silent',
        () => sos(FakeSosOutbox()..failAnswers = true, isSilent: true),
        act: () => answer(tester, 1),
      ),
    );

    Future<void> askIfSafe(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 11));
      await tester.tap(find.byType(OutlinedButton).first);
      await tester.pump();
    }

    testWidgets(
      'question before it ends',
      (tester) => takePictures(
        tester,
        'sos_safe_question',
        () => sos(FakeSosOutbox()),
        act: () => askIfSafe(tester),
      ),
    );

    testWidgets(
      'ended',
      (tester) => takePictures(
        tester,
        'sos_ended',
        () => sos(FakeSosOutbox()),
        act: () async {
          await askIfSafe(tester);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.tap(find.byType(SimpleDialogOption).first);
        },
      ),
    );

    testWidgets(
      'not saved',
      (tester) => takePictures(
        tester,
        'sos_not_saved',
        () => sos(FakeSosOutbox()..failWrites = true),
      ),
    );

    testWidgets(
      'cancelled',
      (tester) => takePictures(
        tester,
        'sos_cancelled',
        () => sos(FakeSosOutbox()..wasPassedOn = true),
        act: () => tester.tap(find.byType(OutlinedButton).first),
      ),
    );
  });

  group('account', () {
    /// Fixed local times, because the pictures show them.
    Future<AccountController> controller({
      bool isSignedIn = false,
      bool isUnlocked = true,
      bool isBlocked = false,
    }) async {
      final phone = AccountOnPhone(start: DateTime(2026, 8, 5, 12));
      if (isSignedIn || isBlocked) await phone.signIn();
      if (isBlocked) phone.server.blockElsewhere(await phone.id);
      phone.server
        ..roles['org_water'] = 'volunteer'
        ..addPhone('dev_old', 'Old phone', seenAt: DateTime(2026, 8, 1, 9, 30))
        ..addPhone(
          'dev_gone',
          'Tablet',
          state: PhoneState.revoked,
          seenAt: DateTime(2026, 7, 20, 18, 5),
        );
      phone.now = DateTime(2026, 8, 5, 14, 18);
      final controller = await phone.open();
      if (isSignedIn && isUnlocked) await controller.unlock(reason: '');
      return controller;
    }

    testWidgets('sign in', (tester) async {
      final account = await controller();
      await takePictures(
        tester,
        'account_sign_in',
        () => AccountScreen(controller: account),
      );
    });

    testWidgets('invitation', (tester) async {
      final account = await controller();
      await takePictures(
        tester,
        'account_invitation',
        () => AccountScreen(controller: account),
        act: () async {
          final button = find
              .descendant(
                of: find.byType(Choices),
                matching: find.byType(OutlinedButton),
              )
              .at(1);
          await tester.ensureVisible(button);
          await tester.pump();
          await tester.tap(button);
        },
      );
    });

    testWidgets('locked', (tester) async {
      final account = await controller(isSignedIn: true, isUnlocked: false);
      await takePictures(
        tester,
        'account_locked',
        () => AccountScreen(controller: account),
      );
    });

    testWidgets('signed in', (tester) async {
      final account = await controller(isSignedIn: true);
      await takePictures(
        tester,
        'account_open',
        () => AccountScreen(controller: account, onUpdates: () {}),
      );
    });

    testWidgets('blocked', (tester) async {
      final account = await controller(isBlocked: true);
      await takePictures(
        tester,
        'account_blocked',
        () => AccountScreen(controller: account),
      );
    });
  });
}

final button = find
    .descendant(of: find.byType(Choices), matching: find.byType(OutlinedButton))
    .at(1);
