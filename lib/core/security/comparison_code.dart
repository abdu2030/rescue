import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Six digits that two people compare, to see that nobody is between their
/// phones.
///
/// It follows "Numeric Comparison" of Bluetooth. The phone that is not first
/// promises its random number before it knows the one of the other phone. So a
/// phone in the middle cannot try numbers until both people see the same code.
/// It has to guess, and is right once in a million connections.
String comparisonCodeFor({
  /// Different for each conversation, and known to these two phones only.
  required List<int> fingerprint,
  required List<int> firstNumber,
  required List<int> secondNumber,
}) {
  final hash = sha256.convert([
    ...utf8.encode('rescuemesh-comparison-v1:'),
    ...fingerprint,
    ...firstNumber,
    ...secondNumber,
  ]).bytes;
  final value = hash.take(4).fold(0, (value, byte) => value * 256 + byte);
  return (value % 1000000).toString().padLeft(6, '0');
}

/// Fixes [number] without telling it.
List<int> promiseOf(List<int> number) =>
    sha256.convert([...utf8.encode('rescuemesh-promise-v1:'), ...number]).bytes;
