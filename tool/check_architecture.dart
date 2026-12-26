import 'dart:io';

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
            content.contains('dart:ui'))) {
      failures.add('$normalized imports Flutter from domain code.');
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
