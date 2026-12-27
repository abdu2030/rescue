import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/foundation/foundation_status.dart';
import 'package:rescue/app/router/rescue_shell.dart';
import 'package:rescue/core/security/app_lock.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';
import 'package:rescue/features/onboarding/onboarding.dart';
import 'package:rescue/features/onboarding/presentation/controllers/authentication_shell_controller.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/evidence_fakes.dart';
import '../support/fake_phone_diagnostics.dart';
import '../support/guest_app.dart';
import '../support/screen_picture.dart';

/// Every screen that somebody outside development can see is in one of the files
/// of this folder, in every style. They are three files, so that they run at the
/// same time.
///
/// After a wanted change, look at the new pictures and store them with
/// `flutter test test/pictures --update-goldens`.
void main() {
  Widget shell({StoredStatus? stored = emptyStorage}) {
    final status = phoneStatus(
      device: const DeviceReading(internet: InternetAccess.none),
      stored: stored,
    );
    return RescueShell(
      foundationStatusController: FoundationStatusController()
        ..showPhone(status),
      phoneStatus: PhoneStatusController(FakePhoneDiagnostics(status)),
      services: guestServices(),
      showsExamples: false,
      onThemeChanged: (_) {},
    );
  }

  group('start', () {
    testWidgets('home', (tester) => takePictures(tester, 'home', shell));

    testWidgets(
      'home without storage',
      (tester) =>
          takePictures(tester, 'home_cannot_save', () => shell(stored: null)),
    );

    for (final (index, name) in ['report', 'safety'].indexed) {
      testWidgets(
        name,
        (tester) => takePictures(
          tester,
          name,
          shell,
          act: () =>
              tester.tap(find.byType(NavigationDestination).at(index + 1)),
        ),
      );
    }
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
    Widget sos(FutureOr<SosOutbox?> outbox) => SosScreen(
      openServices: () async => IncidentReportingServices(
        drafts: FakeDraftStore(),
        sos: await outbox,
      ),
    );

    testWidgets(
      'saving',
      (tester) => takePictures(
        tester,
        'sos_saving',
        () => sos(Completer<SosOutbox?>().future),
      ),
    );

    testWidgets(
      'waiting',
      (tester) =>
          takePictures(tester, 'sos_waiting', () => sos(FakeSosOutbox())),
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
        act: () => tester.tap(find.byType(OutlinedButton)),
      ),
    );
  });

  group('account', () {
    testWidgets(
      'unlock',
      (tester) => takePictures(
        tester,
        'unlock',
        () => const SecureUnlockScreen(showsExamples: false),
      ),
    );

    testWidgets(
      'account',
      (tester) => takePictures(
        tester,
        'account',
        () => AuthenticationShellScreen(
          controller: AuthenticationShellController(
            deviceIdentityRepository: _Identity(),
            appLockController: AppLockController(authenticator: _NoUnlock()),
          ),
        ),
      ),
    );
  });
}

class _Identity implements DeviceIdentityRepository {
  @override
  Future<DeviceIdentity> loadOrCreate() async => DeviceIdentity.fromPublicKey(
    List.filled(32, 7),
    createdAt: DateTime.utc(2026, 8, 6),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoUnlock implements DeviceUnlockAuthenticator {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
