import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/stored_phone.dart';

/// The app and the server of `backend/` together. The server has to run with the
/// test key, see `docs/environments.md`:
///
/// ```bash
/// flutter test --dart-define=RESCUEMESH_TEST_SERVER=http://127.0.0.1:3000 \
///   test/features/server_upload/real_server_test.dart
/// ```
void main() {
  const address = String.fromEnvironment('RESCUEMESH_TEST_SERVER');
  final config = AppEnvironmentConfig(
    environment: AppEnvironment.development,
    apiBaseUri: Uri.tryParse(address),
  );

  StoredPhone phone() {
    final phone = StoredPhone(
      DateTime.now().microsecondsSinceEpoch,
      centreKey: config.centreKey,
      clock: DateTime.now,
      provenTrustLevel: (deviceId) async => deviceId == config.centreServerId
          ? SenderTrustLevel.organisation
          : SenderTrustLevel.guest,
    );
    addTearDown(phone.close);
    return phone;
  }

  /// Until there is nothing more to upload.
  Future<void> upload(StoredPhone phone) async {
    final stock = StoredUploadStock(
      phone.database,
      inbox: phone.inbox,
      outgoing: phone.outgoing,
    );
    final uploads = ServerUploads(
      openStock: () async => stock,
      server: HttpCoordinationServer(config.apiBaseUri!, signer: phone.signer),
      readInternet: () async => InternetAccess.working,
      onChange: () {},
    )..turn(isOn: true);
    addTearDown(uploads.dispose);
    final watch = Stopwatch()..start();
    while ((await stock.load()).isNotEmpty) {
      if (watch.elapsed > const Duration(seconds: 20)) {
        fail('The server did not take them: ${uploads.problem?.name}.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    uploads.dispose();
  }

  test(
    'reports arrive over other phones and directly, and only once',
    () async {
      final (author, first, second) = (phone(), phone(), phone());
      final sos = await author.writeSos();
      final report = await author.writeReport();
      for (final incident in [sos, report]) {
        final message = (await author.give(incident))!;
        await first.inbox.take(message);
        await second.inbox.take(message);
      }

      // Two phones bring the same reports at the same time.
      await Future.wait([upload(first), upload(second)]);
      final answers = [
        for (final item in await first.stock.load())
          if (item.payloadType == PayloadType.messageReceipt &&
              item.onlyFor == null)
            item,
      ];
      expect(answers, hasLength(2));
      expect(await author.stateOf(sos), ReceiptState.queued);
      final back = (await first.stock.give(answers.first))!;
      expect((await author.stock.take(back)).isHere, isTrue);
      // The more important one comes back first.
      expect(await author.stateOf(sos), ReceiptState.received);

      // And its writer has internet too in the end.
      await upload(author);
      expect(await author.stateOf(report), ReceiptState.received);
      final received = {
        for (final receipt in await author.store.incidentReceipts())
          if (receipt.state == ReceiptState.received) receipt.envelopeId,
      };
      expect(received, {
        for (final item in answers)
          (await first.stock.give(item))!.envelope.envelopeId,
      }, reason: 'all phones got the same receipts');
    },
    skip: address.isEmpty ? 'needs a running server' : false,
  );

  test('the server says no more than it must', () async {
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final request = await client.post(
      '127.0.0.1',
      config.apiBaseUri!.port,
      '/api/mobile/gateway/batch',
    );
    final response = await request.close();
    await response.drain<void>();
    expect(response.statusCode, HttpStatus.badRequest);
    expect(response.headers.value('x-powered-by'), isNull);
  }, skip: address.isEmpty ? 'needs a running server' : false);
}
