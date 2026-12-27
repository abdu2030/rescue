import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../support/picture_comparator.dart';
import '../support/rescue_fonts.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await loadRescueFonts();
  WidgetController.hitTestWarningShouldBeFatal = true;
  goldenFileComparator = PictureComparator(goldenFileComparator);
  await testMain();
}
