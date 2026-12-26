import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Digits and letters without the pairs that look alike: 0/O and 1/I.
const _alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

/// Six characters such as `K7M-4QX` that people can read to each other.
///
/// It is calculated from the incident id, so every phone that carries the
/// report shows the same code. It helps to find a report and proves nothing.
String shortCodeFor(String incidentId) {
  final hash = sha256.convert(utf8.encode(incidentId)).bytes;
  final code = [
    for (final byte in hash.take(6)) _alphabet[byte % _alphabet.length],
  ].join();
  return '${code.substring(0, 3)}-${code.substring(3)}';
}
