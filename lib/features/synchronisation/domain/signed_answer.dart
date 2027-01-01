import '../../../core/protocol/message_envelope.dart';
import '../../../core/security/envelope_signing.dart';
import '../../../core/security/server_keys.dart';

/// What the server of the coordination centre said to this phone.
///
/// Throws [FormatException] for everything else, such as the page of a Wi-Fi
/// network, or an answer for another phone.
Future<Map<String, Object?>> readSignedAnswer(
  Object? json, {
  required String type,
  required ServerKeys keys,
  required String deviceId,
}) async {
  if (json case {
    'answer': final Map<String, Object?> answer,
    'signature': final Object? signature,
  } when answer['type'] == type && answer['deviceId'] == deviceId) {
    final signer = await signerOf(
      answer,
      EnvelopeSignature.fromJson(signature),
    );
    if (keys.believes(signer)) return answer;
  }
  throw const FormatException('This is no answer of the server.');
}
