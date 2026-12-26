import 'dart:math';

/// Creates an opaque id such as `att_3f9c…` with 128 random bits.
///
/// Ids never embed names, times, locations, or device details.
String newOpaqueId(String prefix) {
  final random = Random.secure();
  final hex = List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  return '${prefix}_$hex';
}
