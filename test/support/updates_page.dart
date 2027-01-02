import 'package:material_ui/material_ui.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue_device/device_reading.dart';

import 'account_page.dart';
import 'fake_sync.dart';
import 'no_chance.dart';

/// The page about sending and updates, with the real rules and storage, and a
/// pretended server and clock.
class UpdatesOnPhone {
  UpdatesOnPhone._(this.phone) : storage = SyncStockOnPhone(() => phone.now);

  /// Somebody is signed in. At noon, as the pictures show it.
  static Future<UpdatesOnPhone> open() async {
    final phone = AccountOnPhone(start: DateTime(2026, 8, 5, 12));
    await phone.signIn();
    final page = UpdatesOnPhone._(phone);
    final keeper = await phone.keeper();
    late final UpdatesController controller;
    page.sync = OrganisationSync(
      openStock: () async => page.storage.stock,
      server: page.server,
      account: keeper,
      readDevice: () async =>
          DeviceReading(internet: page.internet, isMetered: page.isMetered),
      usesLittleData: () => page.usesLittleData.value,
      onChange: () => controller.refresh(),
      clock: () => phone.now,
      random: NoChance(),
    );
    page.controller = controller = UpdatesController(
      sync: page.sync,
      account: keeper,
      openStock: () async => page.storage.stock,
      clock: () => phone.now,
    );
    return page;
  }

  final AccountOnPhone phone;
  final SyncStockOnPhone storage;
  final server = FakeSyncServer();
  late final OrganisationSync sync;
  late final UpdatesController controller;
  final usesLittleData = ValueNotifier(false);
  InternetAccess internet = InternetAccess.working;
  bool isMetered = false;

  /// The emergencies that somebody wanted to see.
  final opened = <(String, String)>[];

  Widget screen() => ValueListenableBuilder(
    valueListenable: usesLittleData,
    builder: (context, isLittle, _) => UpdatesScreen(
      controller: controller,
      usesLittleData: isLittle,
      onLittleData: (isOn) => usesLittleData.value = isOn,
      onIncident: (organisationId, incidentId) =>
          opened.add((organisationId, incidentId)),
      describeChange: (context, command) =>
          changeLines(context.texts, IncidentChange.read(command.payload)!),
    ),
  );

  Future<void> close() async {
    sync.dispose();
    controller.dispose();
    await storage.database.close();
  }
}
