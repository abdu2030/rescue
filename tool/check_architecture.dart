import 'dart:io';

/// Pages with invented content. Only development builds show them, and each one
/// gets real content and texts together with its feature.
const _examples = {
  'lib/app/config/app_environment.dart',
  'lib/features/assignments/presentation/pages/assignment_inbox_screen.dart',
  'lib/features/emergency_home/presentation/widgets/example_alert.dart',
};

/// What the map files and their letters call things. Nobody reads them.
const _mapWords = {'Feature', 'Point', 'Polygon', 'Ethiopic'};

void main() {
  final lib = Directory('lib');
  if (!lib.existsSync()) {
    stderr.writeln('Architecture check failed: lib/ was not found.');
    exit(1);
  }

  final failures = <String>[];
  final dartFiles = lib
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'));

  for (final file in dartFiles) {
    final normalized = file.path.replaceAll('\\', '/');
    final content = file.readAsStringSync();

    if (normalized.contains('/domain/') &&
        (content.contains('package:flutter/') ||
            content.contains('package:material_ui/') ||
            content.contains('package:cupertino_ui/') ||
            content.contains('l10n/') ||
            content.contains('dart:ui'))) {
      failures.add('$normalized imports Flutter or texts from domain code.');
    }

    if (normalized.contains('/presentation/') &&
        RegExp(r'''import ['"][^'"]*/data/''').hasMatch(content)) {
      failures.add(
        '$normalized imports a data implementation from presentation.',
      );
    }

    if (!normalized.startsWith('packages/rescue_mesh_transport/') &&
        (content.contains('MethodChannel') ||
            content.contains('package:flutter/services.dart'))) {
      failures.add('$normalized directly references platform-channel APIs.');
    }

    if (!normalized.endsWith('tokens/rescue_icons.dart') &&
        RegExp(r'\bIcons\.').hasMatch(content)) {
      failures.add('$normalized uses an icon that is not in RescueIcons.');
    }

    if (_isSeenByPeople(normalized)) {
      final drawsMap = normalized.contains('/presentation/drawing/');
      for (final text in _fixedTexts(content)) {
        if (drawsMap && _mapWords.contains(text)) continue;
        failures.add('$normalized has the fixed text "$text".');
      }
    }

    final featureMatch = RegExp(
      r'lib/features/([^/]+)/',
    ).firstMatch(normalized);
    if (featureMatch == null) continue;

    final currentFeature = featureMatch.group(1);
    final privateFeatureImports = RegExp(
      r'''import ['"](?:package:rescue/|(?:\.\./)+)?(?:lib/)?features/([^/]+)/(data|presentation)/''',
    ).allMatches(content);

    for (final match in privateFeatureImports) {
      if (match.group(1) != currentFeature) {
        failures.add(
          '$normalized imports another feature private ${match.group(2)} layer.',
        );
      }
    }
  }

  if (failures.isNotEmpty) {
    stderr.writeln('Architecture check failed:');
    for (final failure in failures) {
      stderr.writeln('- $failure');
    }
    exit(1);
  }

  stdout.writeln('Architecture check passed.');
}

/// Everything that people read belongs into the language files.
bool _isSeenByPeople(String path) =>
    !_examples.contains(path) &&
    (path.startsWith('lib/app/') ||
        path.startsWith('lib/design_system/') ||
        path.contains('/presentation/'));

/// Words with a space between them, or one word with a capital letter.
Iterable<String> _fixedTexts(String content) sync* {
  const fonts = {'Barlow', 'Noto Sans', 'Noto Sans Ethiopic'};
  final words = RegExp(r'[A-Za-z]{2,}[,.:]? [A-Za-z]{2,}|^[A-Z][a-z]+\W?$');
  for (final line in content.split('\n')) {
    if (RegExp(r'^\s*(//|import |export )|Error\(').hasMatch(line)) continue;
    for (final match in RegExp(r"'((?:[^'\\]|\\.)*)'").allMatches(line)) {
      final text = match[1]!.replaceAll(RegExp(r'\$\{[^}]*\}'), '');
      if (!fonts.contains(text) && words.hasMatch(text)) yield text;
    }
  }
}
