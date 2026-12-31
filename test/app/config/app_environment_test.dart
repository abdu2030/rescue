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

  test('nobody believes the test server about a real report', () {
    for (final environment in AppEnvironment.values) {
      final config = AppEnvironmentConfig(
        environment: environment,
        apiBaseUri: null,
      );
      expect(
        config.centreServerId == null,
        config.centreKey == null,
        reason: environment.name,
      );
    }
  });

  test('a server without a certificate is only for developers', () {
    Uri? address(String text, AppEnvironment environment) =>
        AppEnvironmentConfig.serverAddress(text, environment);

    for (final environment in AppEnvironment.values) {
      expect(address('', environment), isNull);
      expect(
        address('https://example.invalid/api', environment)!.host,
        'example.invalid',
      );
      for (final wrong in [
        'example.invalid',
        'https://',
        'ftp://example.invalid',
      ]) {
        expect(() => address(wrong, environment), throwsArgumentError);
      }
      final open = 'http://10.0.2.2:3000';
      if (environment == AppEnvironment.development) {
        expect(address(open, environment)!.port, 3000);
      } else {
        expect(() => address(open, environment), throwsArgumentError);
      }
    }
  });
}
