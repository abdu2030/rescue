import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/design_system/tokens/rescue_type.dart';
import 'package:rescue/l10n/texts.dart';

import '../support/english_texts.dart';
import '../support/filler_texts.dart';

void main() {
  test('the filler is 40 % longer on the screen than English', () async {
    double widthOf(RescueLocalizations texts) =>
        [
          texts.homeNoReplacement,
          texts.sosHold,
          texts.reportTitle,
          texts.sosSecondsLeft(8),
          texts.incidentType('violence'),
          texts.stateQueuedNote,
          texts.reportsMissingNote('14:18'),
        ].fold(0, (sum, text) {
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: const TextStyle(
                fontFamily: RescueType.family,
                fontFamilyFallback: RescueType.fallback,
                fontSize: 16,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          return sum + painter.width;
        });

    final filler = await FillerTexts.delegate.load(const Locale('am'));
    expect(widthOf(filler) / widthOf(englishTexts), closeTo(1.4, 0.05));
  });
}
