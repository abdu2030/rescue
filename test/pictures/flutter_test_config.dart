import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/picture_comparator.dart';

/// Tests draw every letter as a box unless the fonts are loaded.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final families = jsonDecode(await rootBundle.loadString('FontManifest.json'));
  for (final family in (families as List).cast<Map<String, Object?>>()) {
    final loader = FontLoader(family['family']! as String);
    for (final font
        in (family['fonts']! as List).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(font['asset']! as String));
    }
    await loader.load();
  }
  WidgetController.hitTestWarningShouldBeFatal = true;
  goldenFileComparator = PictureComparator(goldenFileComparator);
  await testMain();
}
