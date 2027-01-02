import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue/l10n/time_text.dart';

void main() {
  Future<BuildContext> phoneWith(
    WidgetTester tester, {
    required bool uses24Hours,
  }) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: MediaQuery(
          data: MediaQueryData(alwaysUse24HourFormat: uses24Hours),
          child: Builder(
            builder: (inner) {
              context = inner;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    return context;
  }

  final now = DateTime(2026, 8, 7, 14, 18, 30);

  testWidgets('a time with AM or PM stays on one line', (tester) async {
    final context = await phoneWith(tester, uses24Hours: false);
    expect(
      timeText(context, DateTime(2026, 8, 7, 14, 6), now),
      '12 min ago (2:06\u00a0PM)',
    );
    expect(
      timeText(context, DateTime(2026, 8, 6, 9), now),
      '1 day ago (Thu, Aug 6, 9:00\u00a0AM)',
    );
  });

  testWidgets('a clock that was wrong by years gives no time', (tester) async {
    final context = await phoneWith(tester, uses24Hours: true);
    final wrong = DateTime(1970, 1, 1, 0, 12);
    expect(timeText(context, wrong, now), 'Time not known');
    // As long as it is wrong, it still tells how long ago.
    expect(
      timeText(context, wrong, DateTime(1970, 1, 1, 0, 24)),
      '12 min ago (00:12)',
    );
  });

  testWidgets('says how long ago first, and never invents an age', (
    tester,
  ) async {
    final context = await phoneWith(tester, uses24Hours: true);
    for (final (time, text) in [
      (DateTime(2026, 8, 7, 14, 18), 'Just now (14:18)'),
      (DateTime(2026, 8, 7, 14, 6), '12 min ago (14:06)'),
      (DateTime(2026, 8, 7, 13, 18, 31), '59 min ago (13:18)'),
      (DateTime(2026, 8, 7, 12), '2 h ago (12:00)'),
      (DateTime(2026, 8, 6, 23, 10), '15 h ago (Thu, Aug 6, 23:10)'),
      (DateTime(2026, 8, 6, 14), '1 day ago (Thu, Aug 6, 14:00)'),
      (DateTime(2026, 8, 4, 9), '3 days ago (Tue, Aug 4, 09:00)'),
      // From a phone with a wrong clock.
      (DateTime(2026, 8, 7, 15), '15:00'),
      (DateTime(2026, 8, 9, 15), 'Sun, Aug 9, 15:00'),
    ]) {
      expect(timeText(context, time, now), text);
    }
  });
}
