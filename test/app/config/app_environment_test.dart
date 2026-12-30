import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/config/app_environment.dart';

void main() {
  test('only developers see invented data and other roles', () {
    for (final environment in AppEnvironment.values) {
      final config = AppEnvironmentConfig(
        environment: environment,
        apiBaseUri: Uri.parse('https://example.invalid'),
      );
      expect(
        config.showsExamples,
        environment == AppEnvironment.development,
        reason: environment.name,
      );
    }
  });

  test('nobody locks a real report with the test key', () {
    for (final environment in AppEnvironment.values) {
      final key = AppEnvironmentConfig(
        environment: environment,
        apiBaseUri: Uri.parse('https://example.invalid'),
      ).centreKey;
      // Once there is a real centre, this expects its key.
      expect(
        key == null,
        environment == AppEnvironment.production,
        reason: environment.name,
      );
      if (key != null) expect(key.organisationId, contains('test'));
    }
  });
}
