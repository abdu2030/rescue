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
    const apiBaseUrl = String.fromEnvironment(
      'RESCUEMESH_API_BASE_URL',
      defaultValue: 'http://10.0.2.2:3000',
    );

    return AppEnvironmentConfig(
      environment: AppEnvironmentParser.parse(environmentName),
      apiBaseUri: Uri.parse(apiBaseUrl),
    );
  }

  final AppEnvironment environment;
  final Uri apiBaseUri;

  bool get usesProductionData => environment == AppEnvironment.production;

  /// Reports are locked with it before they leave the phone, so that nobody on
  /// the way can read them. Null in the version for real use, because no real
  /// coordination centre exists yet. Its reports stay on the phone.
  CentreKey? get centreKey => usesProductionData ? null : _testCentre;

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
