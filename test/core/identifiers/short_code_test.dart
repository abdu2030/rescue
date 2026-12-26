import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/identifiers/opaque_id.dart';
import 'package:rescue/core/identifiers/short_code.dart';

void main() {
  test('is the same on every phone and has no look-alikes', () {
    const id = 'inc_0b7e4a1d93c25f6880e4d7b1a2c93f56';
    expect(shortCodeFor(id), shortCodeFor(id));

    final codes = {
      for (var i = 0; i < 2000; i++) shortCodeFor(newOpaqueId('inc')),
    };
    final readable = RegExp(r'^[2-9A-HJ-NP-Z]{3}-[2-9A-HJ-NP-Z]{3}$');
    expect(codes, everyElement(matches(readable)));
    expect(codes.length, greaterThan(1990));
  });
}
