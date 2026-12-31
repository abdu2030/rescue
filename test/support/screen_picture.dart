import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/l10n/report_travel.dart';
import 'package:rescue/l10n/texts.dart';

import 'filler_texts.dart';
import 'package:rescue/app/theme/rescue_theme.dart';

/// The ways in which every screen is drawn.
enum PictureStyle {
  light,
  night(isNight: true),
  large(textScale: 2),
  amharic(isFiller: true),

  /// Every screen must hold this too. It is not stored as a picture, because
  /// long words break at this size.
  longest(isFiller: true, textScale: 2, isStored: false);

  const PictureStyle({
    this.isNight = false,
    this.textScale = 1,
    this.isFiller = false,
    this.isStored = true,
  });

  final bool isNight;
  final double textScale;

  /// Letters without meaning, see [FillerTexts].
  final bool isFiller;
  final bool isStored;
}

/// A small phone, as most people have.
const _phone = Size(360, 640);

/// Draws [screen] in each style, checks that no text is cut off, and compares it
/// with the stored picture. [act] brings the screen into the right state. A
/// finger is on [held] while the picture is taken. [travel] is true for all
/// pages that open.
Future<void> takePictures(
  WidgetTester tester,
  String name,
  Widget Function() screen, {
  Future<void> Function()? act,
  Finder? held,
  ReportTravel travel = ReportTravel.staysHere,
}) async {
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final differences = <String>[];

  for (final style in PictureStyle.values) {
    tester.view.physicalSize = _phone;
    await tester.pumpWidget(
      MaterialApp(
        key: ValueKey(style),
        debugShowCheckedModeBanner: false,
        supportedLocales: [
          style.isFiller ? const Locale('am') : const Locale('en'),
        ],
        localizationsDelegates: [
          if (style.isFiller) FillerTexts.delegate,
          ...RescueLocalizations.localizationsDelegates,
        ],
        theme: style.isNight ? RescueTheme.night() : RescueTheme.light(),
        builder: (context, child) => ReportTravelScope(
          travel: travel,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(style.textScale),
              alwaysUse24HourFormat: true,
            ),
            child: child!,
          ),
        ),
        home: screen(),
      ),
    );
    await _settle(tester);
    await act?.call();
    await _settle(tester);

    // High enough to show the whole page.
    for (var i = 0; i < 4 && _rest() > 0; i++) {
      tester.view.physicalSize += Offset(0, _rest());
      await _settle(tester);
    }
    await _loadImages(tester);
    await _settle(tester);
    TestGesture? finger;
    if (held != null) {
      finger = await tester.startGesture(tester.getCenter(held));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
    }

    final reason = '$name, ${style.name}';
    expect(tester.takeException(), isNull, reason: reason);
    if (!style.isStored) {
      await finger?.cancel();
      continue;
    }
    expect(cutOffTexts(), isEmpty, reason: reason);
    // Compares every style before it fails, to show the whole difference.
    try {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/${style.name}/$name.png'),
      );
    } on TestFailure catch (difference) {
      differences.add('$reason: ${difference.message}');
    }
    await finger?.cancel();
  }
  // Ends the timers of the last screen.
  await tester.pumpWidget(const SizedBox());
  if (differences.isNotEmpty) fail(differences.join('\n'));
}

/// Texts that end too early, or that break in the middle of a word. The id of a
/// device and an e-mail address may break, because they are one long word.
List<String> cutOffTexts() => [
  for (final element in find.byType(RichText).evaluate())
    if (element.renderObject case final RenderParagraph text
        when text.hasSize && text.size.width > 0)
      if (text.didExceedMaxLines ||
          text.getMinIntrinsicWidth(double.infinity) > text.size.width + 1 &&
              !text.text.toPlainText().contains(RegExp('dev_|@')))
        text.text.toPlainText(),
];

/// Not until nothing moves, because some screens show progress.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// What does not fit on the phone without scrolling.
double _rest() {
  var rest = 0.0;
  for (final element in find.byType(Scrollable).evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis == Axis.vertical &&
        position.hasContentDimensions &&
        position.maxScrollExtent > rest) {
      rest = position.maxScrollExtent;
    }
  }
  return rest.ceilToDouble();
}

Future<void> _loadImages(WidgetTester tester) => tester.runAsync(() async {
  for (final element in find.byType(Image).evaluate()) {
    await precacheImage((element.widget as Image).image, element);
  }
});
