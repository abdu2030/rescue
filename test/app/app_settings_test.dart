import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app_settings.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/features/position/position.dart';

import '../support/memory_secure_store.dart';

void main() {
  test('choices are still there after a restart', () async {
    final store = MemorySecureStore();
    final first = AppSettings(store);
    await first.showAs(ThemeMode.system);
    await first.useHand(isLeft: true);
    await first.searchForPhones(isOn: false);
    await first.useLittleData(isOn: true);
    await first.giveInSos(PositionChoice.roughly);
    expect(first.isNotKept, isFalse);

    final second = AppSettings(store);
    await second.load();
    expect(second.display, ThemeMode.system);
    expect(second.isLeftHanded, isTrue);
    expect(second.searchesForPhones, isFalse);
    expect(second.usesLittleData, isTrue);
    expect(second.sosPosition, PositionChoice.roughly);
  });

  test('says nothing about the search before it knows the choice', () async {
    for (final store in [MemorySecureStore(), _BrokenStore()]) {
      final settings = AppSettings(store);
      expect(settings.searchesForPhones, isNull);
      await settings.load();
      expect(settings.searchesForPhones, isTrue);
    }
  });

  test(
    'begins light and right without a choice, or with a strange one',
    () async {
      for (final values in [
        <String, String>{},
        {
          'rescuemesh.settings.display': 'purple',
          'rescuemesh.settings.hand': 'both',
          'rescuemesh.settings.sosPosition': 'everywhere',
        },
      ]) {
        final settings = AppSettings(
          MemorySecureStore()..values.addAll(values),
        );
        await settings.load();
        expect(settings.display, ThemeMode.light);
        expect(settings.isLeftHanded, isFalse);
        expect(settings.usesLittleData, isFalse);
        expect(settings.sosPosition, PositionChoice.exact);
      }
    },
  );

  test('a store that does not open changes nothing, and says so', () async {
    final settings = AppSettings(_BrokenStore());
    await settings.load();
    expect(settings.display, ThemeMode.light);

    await settings.showAs(ThemeMode.dark);
    expect(settings.display, ThemeMode.dark);
    expect(settings.isNotKept, isTrue);
  });

  test('an SOS waits for the choice about its position', () async {
    final settings = AppSettings(
      MemorySecureStore()..values['rescuemesh.settings.sosPosition'] = 'none',
    );
    unawaited(settings.load());
    expect(settings.sosPosition, PositionChoice.exact);
    expect(await settings.readSosPosition(), PositionChoice.none);
  });

  test('a choice is not undone by a slow start', () async {
    final store = MemorySecureStore()
      ..values['rescuemesh.settings.display'] = 'light'
      ..values['rescuemesh.settings.search'] = 'off';
    final settings = AppSettings(store);
    final loading = settings.load();
    final choosing = settings.showAs(ThemeMode.dark);
    await Future.wait([loading, choosing]);
    expect(settings.display, ThemeMode.dark);
    // Another choice than the one that the person changed.
    expect(settings.searchesForPhones, isFalse);
  });
}

class _BrokenStore implements SecureKeyValueStore {
  @override
  Future<void> delete(String key) => throw StateError('locked');

  @override
  Future<String?> read(String key) async => throw StateError('locked');

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('locked');
}
