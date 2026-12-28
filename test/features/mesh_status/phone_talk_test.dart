import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/mesh_status/domain/known_phones.dart';
import 'package:rescue/features/mesh_status/domain/phone_talk.dart';

void main() {
  Matcher refuses(Refusal reason) => throwsA(
    isA<RefusedException>().having((it) => it.reason, 'reason', reason),
  );

  test('a phone cannot fill the memory with words', () async {
    final queue = FrameQueue();
    final frame = Uint8List(16 * 1024);
    // It may say a lot, as long as somebody reads it.
    for (var i = 0; i < 100; i++) {
      queue.add(frame);
      expect(await queue.next(), hasLength(frame.length));
    }
    var kept = 0;
    for (var i = 0; i < 100; i++) {
      queue.add(frame);
    }
    try {
      while (true) {
        await queue.next();
        kept++;
      }
    } on RefusedException catch (error) {
      expect(error.reason, Refusal.notProven);
    }
    expect(kept * frame.length, lessThan(FrameQueue.mostUnread));
    await expectLater(queue.next(), refuses(Refusal.silent));
  });

  test('empty words need memory too', () async {
    final queue = FrameQueue();
    for (var i = 0; i < 100000; i++) {
      queue.add(Uint8List(0));
    }
    var kept = 0;
    await expectLater(() async {
      while (true) {
        await queue.next();
        kept++;
      }
    }(), refuses(Refusal.notProven));
    expect(kept, lessThan(5000));
  });

  test('ends when the phone leaves', () async {
    final queue = FrameQueue();
    final next = queue.next();
    queue.close();
    await expectLater(next, refuses(Refusal.silent));
    queue.add(Uint8List(1));
  });
}
