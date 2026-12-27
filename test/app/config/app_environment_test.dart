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
}
