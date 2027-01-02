import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';

import 'app_services.dart';
import 'app_settings.dart';
import 'config/app_environment.dart';
import 'server_work.dart';

/// What Android starts when there is internet and the app is closed. There is no
/// screen, and nothing that needs one.
Future<void> workInBackground() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await takeWork(
    AppServices.onDevice(AppEnvironmentConfig.current, hasScreen: false),
  );
}

/// Does one round for each call, and closes the storage before it answers. So the
/// app never has to share it.
Future<void> takeWork(
  AppServices services, {
  DateTime Function() clock = DateTime.now,
}) {
  ServerWork? work;
  var isStopped = false;
  return services.device.takeWork(
    hasScreen: false,
    onStop: () {
      isStopped = true;
      work?.dispose();
    },
    (failures) async {
      final settings = AppSettings(services.settingsStore);
      try {
        await settings.load();
        final current = work = ServerWork(
          services,
          settings: settings,
          onUploaded: () {},
          onSynchronised: () {},
          onRecords: () {},
          onMaps: () {},
          failures: failures,
          clock: clock,
        );
        if (!isStopped) await current.workOnce();
        return current.nextWork(isClosing: false);
      } finally {
        work?.dispose();
        settings.dispose();
        await services.closeStorage();
      }
    },
  );
}
