import '../../core/security/sealed_payload.dart';

enum AppEnvironment { development, staging, exercise, production }

class AppEnvironmentConfig {
  const AppEnvironmentConfig({
    required this.environment,
    required this.apiBaseUri,
  });

  static AppEnvironmentConfig get current {
    const environmentName = String.fromEnvironment(
      'RESCUEMESH_ENV',
      defaultValue: 'development',
    );
    const apiBaseUrl = String.fromEnvironment('RESCUEMESH_API_BASE_URL');

    final environment = AppEnvironmentParser.parse(environmentName);
    return AppEnvironmentConfig(
      environment: environment,
      apiBaseUri: serverAddress(apiBaseUrl, environment),
    );
  }

  final AppEnvironment environment;

  /// Where the server of the coordination centre is. Without one, reports travel
  /// only over phones nearby.
  final Uri? apiBaseUri;

  /// Throws when others on the way could read which phone uploads what. Only a
  /// developer may use a server without a certificate.
  static Uri? serverAddress(String text, AppEnvironment environment) {
    if (text.isEmpty) return null;
    final address = Uri.tryParse(text);
    final isAllowed = switch (address) {
      Uri(scheme: 'https', :final host) => host.isNotEmpty,
      Uri(scheme: 'http', :final host) =>
        host.isNotEmpty && environment == AppEnvironment.development,
      _ => false,
    };
    if (isAllowed) return address;
    throw ArgumentError.value(
      text,
      'RESCUEMESH_API_BASE_URL',
      'An https address is needed outside of development.',
    );
  }

  bool get usesProductionData => environment == AppEnvironment.production;

  /// Reports are locked with it before they leave the phone, so that nobody on
  /// the way can read them. Null in the version for real use, because no real
  /// coordination centre exists yet. Its reports stay on the phone.
  CentreKey? get centreKey => usesProductionData ? null : _testCentre;

  /// The only device that can say for the centre that a report arrived there.
  String? get centreServerId => usesProductionData ? null : _testServerId;

  /// Invented alerts, tasks and people, and the switch that shows the app as
  /// another role. Everybody else could take them for real, so only developers
  /// see them.
  bool get showsExamples => environment == AppEnvironment.development;

  bool get allowsExerciseLabels => environment == AppEnvironment.exercise;

  String get appTitle => switch (environment) {
    AppEnvironment.production => 'RescueMesh',
    AppEnvironment.exercise => 'RescueMesh Exercise',
    AppEnvironment.staging => 'RescueMesh Staging',
    AppEnvironment.development => 'RescueMesh Dev',
  };
}

class AppEnvironmentParser {
  static AppEnvironment parse(String value) {
    for (final environment in AppEnvironment.values) {
      if (environment.name == value) return environment;
    }

    throw ArgumentError.value(
      value,
      'RESCUEMESH_ENV',
      'Supported values are development, staging, exercise, and production.',
    );
  }
}

/// Only for tests. The secret half is not in this repository, and is worth nothing
/// outside of tests.
final _testCentre = CentreKey(
  organisationId: 'org_rescuemesh_test_centre',
  publicKey: 'ZZ0dupR4RZZBj4hiEBFL583CHuxLqWTmA7c2WiEhHjU',
);

/// The name of the key with which the test server signs. The same holds for its
/// secret half.
const _testServerId = 'dev_9c119f07fc6d9007c70d24ae';
