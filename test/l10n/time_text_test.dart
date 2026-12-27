import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue/l10n/time_text.dart';

void main() {
  testWidgets('says how long ago first, and never invents an age', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: MediaQuery(
          data: const MediaQueryData(alwaysUse24HourFormat: true),
          child: Builder(
            builder: (inner) {
              context = inner;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final now = DateTime(2026, 8, 7, 14, 18, 30);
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
