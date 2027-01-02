@Timeout(Duration(minutes: 3))
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/server_connection.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/protocol/unknown_time.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/features/public_records/public_records.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import '../support/bad_line.dart';
import '../support/maps_on_phone.dart';
import '../support/member_phone.dart';
import '../support/real_server.dart';

/// What somebody wrote, and when on the clock of their phone.
typedef _Written = ({NewCommand command, DateTime at});

class _Member {
  _Member(
    this.name,
    int seed, {
    required Uri address,
    required String serverId,
  }) {
    phone = MemberPhone(
      seed,
      address: address,
      serverId: serverId,
      clock: () => DateTime.now().add(wrongBy),
    );
  }

  final String name;

  /// By how much the clock of the phone is wrong.
  Duration wrongBy = Duration.zero;
  late final MemberPhone phone;
  late String id;

  /// By the number of the message.
  final written = <String, _Written>{};

  Future<void> write(NewCommand command) async {
    Future<Set<String>> numbers() async => {
      for (final it in await phone.stock.waiting(id)) it.id,
    };
    final before = await numbers();
    final at = phone.phone.clock();
    await phone.stock.write([command]);
    final number = (await numbers()).difference(before).single;
    written[number] = (command: command, at: at);
  }

  /// What became of everything that this phone still has of it.
  Future<Map<String, (CommandState, CommandRefusal?)>> states() async => {
    for (final row
        in await phone.phone.database
            .customSelect('SELECT * FROM sync_commands')
            .get())
      row.read('message_id'): (
        CommandState.values.byName(row.read('state')),
        CommandRefusal.values.asNameMap()[row.readNullable<String>('refusal')],
      ),
  };
}

/// The app and the real server with everything that goes wrong between them. The
/// test starts the server by itself, see "App and Server Together" in
/// `docs/environments.md`.
void main() {
  group('with the real server,', _tests, skip: RealServer.skip);
}

void _tests() {
  const password = 'seven green lanterns';
  final incidents = ['inc_${'1' * 32}', 'inc_${'2' * 32}'];

  late RealServer server;
  late BadLine line;
  late _Member chief;
  late Office office;
  late String organisationId;
  final members = <_Member>[];
  var phones = 0;
  var organisations = 0;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    server = await RealServer.start();
  });
  tearDownAll(() => server.remove());

  /// Each test has an organisation with people of its own.
  String emailOf(String name) => '$name.$organisations@example.org';

  _Member newPhone(String name) {
    final it = _Member(
      name,
      ++phones,
      address: line.address,
      serverId: server.id,
    );
    addTearDown(it.phone.close);
    return it;
  }

  Future<_Member> signIn(String name, {String? code}) async {
    final it = newPhone(name);
    final account = await it.phone.account.signIn(
      email: emailOf(name),
      password: password,
      label: name,
      invitation: code,
    );
    it.id = account.authorisation.snapshot.accountId;
    return it;
  }

  Future<_Member> join(String name) async {
    final it = await signIn(name, code: await office.invite(emailOf(name)));
    members.add(it);
    return it;
  }

  setUp(() async {
    if (!server.isRunning) await server.startAgain();
    organisations++;
    line = await BadLine.to(server);
    addTearDown(line.close);
    chief = await signIn(
      'chief',
      code: await server.addOrganisation(emailOf('chief')),
    );
    members
      ..clear()
      ..add(chief);
    final account = (await chief.phone.account.load())!;
    organisationId =
        account.authorisation.snapshot.grants.single.organisationId;
    office = Office(server.address, account.session, organisationId);
    addTearDown(office.close);
  });

  Future<void> assign(_Member to, String incidentId, {bool isOpen = true}) =>
      chief.write(
        assignmentFor(
          to.id,
          incidentId,
          by: chief.id,
          organisationId: organisationId,
          isOpen: isOpen,
        ),
      );

  /// The area that [by] works for, as far as their phone knows.
  Future<String?> areaOf(_Member by) async {
    final account = await by.phone.account.load();
    return account
        ?.authorisation
        .snapshot
        .grants
        .firstOrNull
        ?.regionIds
        .firstOrNull;
  }

  Future<void> note(_Member by, String incidentId, String text) async =>
      by.write(
        noteAbout(
          incidentId,
          text,
          by: by.id,
          organisationId: organisationId,
          regionId: await areaOf(by),
        ),
      );

  /// One round of each phone, without any problem.
  Future<void> updateAll() async {
    for (final it in members) {
      await it.phone.sync.updateNow();
      expect(it.phone.sync.problem, isNull, reason: it.name);
    }
  }

  /// The next question has this [fault], and the ones after it have none.
  void breakOnce(LineFault fault) {
    var isOver = false;
    line.faultOf = (_) {
      if (isOver) return LineFault.none;
      isOver = true;
      return fault;
    };
  }

  Future<void> repair() async {
    if (!server.isRunning) await server.startAgain();
  }

  /// The numbers of what members said about emergencies, as this phone has them.
  Future<Set<String>> notesOn(_Member it) async => {
    for (final subject in (await it.phone.news()).keys)
      if (subject.startsWith('incident/')) subject.split('/')[2],
  };

  test('a map comes over a line that breaks again and again', () async {
    // Nobody has to sign in for it.
    final guest = newPhone('guest').phone;
    final keys = ServerKeys(server.id);
    final records = StoredRecords(guest.phone.store, keys: keys);
    final maps = MapsOnPhone(
      start: DateTime.now(),
      from: HttpMapSource(ServerConnection(line.address)),
      readOffers: () async {
        final known = await records.load();
        return (editions: known.maps, isComplete: known.fetchedAt != null);
      },
    );
    addTearDown(maps.close);
    Future<void> askServer() async {
      final page = HttpRecordServer(
        ServerConnection(server.address),
        keys: keys,
        isExercise: true,
      );
      final after = (await records.bookmark())?.cursor;
      await records.keepPage(await page.pull(after: after), after: after);
      page.close();
      maps.downloads.offersChanged();
      await maps.settle();
    }

    Future<void> publish(int version, Uint8List file) async {
      final path = 'maps/practice-$version.pmtiles';
      await server.putDownload(path, file);
      await server.publish({
        'payloadType': PayloadType.download,
        // The server adds the size and the hash.
        'payload': {
          ...editionOf(
            file,
            areaId: 'download_map_practice',
            version: version,
            madeOn: DateTime.utc(2026, 7, 24),
            endsOn: DateTime.utc(2099),
          ).toJson(),
          'path': path,
        }..removeWhere((name, _) => name == 'bytes' || name == 'sha256'),
      });
    }

    final file = mapWith(3000000);
    await publish(1, file);
    maps.downloads.turn(isOn: true);
    await askServer();

    final faults = [
      LineFault.cutInside,
      LineFault.cutBefore,
      LineFault.signInPage,
      LineFault.noServer,
      LineFault.cutInside,
      LineFault.cutAfter,
      LineFault.serverDies,
      LineFault.twice,
    ];
    line.faultOf = (path) => path.contains('/downloads/') && faults.isNotEmpty
        ? faults.removeAt(0)
        : LineFault.none;
    final parts = <int>[];
    for (var i = 0; i < 12; i++) {
      if (!server.isRunning) await server.startAgain();
      await maps.downloads.load('download_map_practice', alsoMobile: false);
      await maps.settle();
      if (maps.area.loading case final it?) parts.add(it.loadedBytes);
      if (maps.area.active != null) break;
    }

    expect(faults, isEmpty);
    // A half of what was missing came each time, and nothing came twice.
    expect(parts.toSet(), containsAll([1500000, 2250000]));
    expect([...parts]..sort(), parts);
    final name = await maps.fileOf(MapState.active);
    expect(File(name!).readAsBytesSync(), file);

    // The next version replaces it, and then the server takes it back.
    final next = mapWith(200000, seed: 2);
    await publish(2, next);
    await askServer();
    expect(await maps.versions(), {MapState.active: 2, MapState.earlier: 1});
    await server.withdraw('download/download_map_practice');
    await askServer();
    expect(maps.area.withdrawnAt, isNotNull);
    expect(maps.area.active!.version, 2);
  });

  test(
    'an SOS comes back confirmed over two phones, whatever breaks',
    () async {
      for (final fault in LineFault.values) {
        // Its battery was empty, so nobody knows when it was written.
        final author = newPhone('author')
          ..wrongBy = const Duration(days: -20000);
        final [friend, stranger, other] = [
          for (final name in ['friend', 'stranger', 'other']) newPhone(name),
        ];
        final sos = await author.phone.phone.writeSos();
        final report = await author.phone.phone.writeReport();
        for (final incident in [sos, report]) {
          final first = (await author.phone.phone.give(incident))!;
          await friend.phone.phone.inbox.take(first);
          final onward = await friend.phone.phone.outgoing.give(
            keyId: first.envelope.signature.keyId,
            messageId: first.envelope.messageId,
          );
          await stranger.phone.phone.inbox.take(onward!);
          await other.phone.phone.inbox.take(first);
        }

        breakOnce(fault);
        await stranger.phone.upload(beforeNextTry: repair);
        // The same reports come once more. The answer is the same one.
        await other.phone.upload();
        author.phone.phone.restart();
        for (final (from, to) in [
          (stranger, friend),
          (friend, author),
          (other, author),
        ]) {
          for (final item in await from.phone.phone.stock.load()) {
            if (item.payloadType != PayloadType.messageReceipt) continue;
            if (item.onlyFor != null || item.leavesAt == null) continue;
            final answer = await from.phone.phone.stock.give(item);
            await to.phone.phone.stock.take(answer!);
          }
        }

        for (final incident in [sos, report]) {
          expect(
            await author.phone.phone.stateOf(incident),
            ReceiptState.received,
            reason: fault.name,
          );
        }
        final confirmed = [
          for (final receipt
              in await author.phone.phone.store.incidentReceipts())
            if (receipt.state == ReceiptState.received) receipt.envelopeId,
        ];
        expect(confirmed, hasLength(2), reason: fault.name);
        expect(await author.phone.phone.refusals, isEmpty, reason: fault.name);
      }
    },
  );

  test('what somebody says arrives once, wherever the line breaks', () async {
    final abeba = await join('abeba');
    await assign(abeba, incidents.first);
    await updateAll();
    for (final fault in LineFault.values) {
      // A round asks for what the phone may do, then tells, then fetches.
      for (final at in ['authorisation', 'push', 'pull']) {
        final before = await notesOn(chief);
        await note(abeba, incidents.first, '${fault.name} at $at');
        var isOver = false;
        line.faultOf = (path) {
          if (isOver || !path.endsWith(at)) return LineFault.none;
          isOver = true;
          return fault;
        };
        // After a new start it asks what it may do in any case.
        abeba.wrongBy += const Duration(hours: 1);
        await abeba.phone.sync.updateNow();
        expect(isOver, isTrue, reason: '${fault.name} at $at');
        final isFine = fault == LineFault.none || fault == LineFault.twice;
        if (isFine) expect(abeba.phone.sync.problem, isNull);
        await repair();
        line.faultOf = (_) => LineFault.none;
        await abeba.phone.sync.updateNow();
        expect(abeba.phone.sync.problem, isNull);
        await chief.phone.sync.updateNow();
        expect((await notesOn(chief)).difference(before), {
          abeba.written.keys.last,
        }, reason: '${fault.name} at $at');
        expect(
          (await abeba.states())[abeba.written.keys.last]!.$1,
          CommandState.received,
        );
      }
    }
  });

  test('six people write at the same moment, and nothing gets lost', () async {
    final team = [
      for (final name in ['abeba', 'dawit', 'hana', 'sara', 'tola', 'yonas'])
        await join(name),
    ];
    for (final it in team) {
      await assign(it, incidents.first);
    }
    await updateAll();
    Future<void> count(_Member by, int people, {bool decides = false}) async {
      final told = await by.phone.stock.incidentChanges(by.id);
      await by.write(
        NewCommand.incidentChange(
          IncidentChange(
            accountId: by.id,
            incidentId: incidents.first,
            answers: {
              IncidentQuestion.peopleAffected: IncidentAnswer(
                people,
                seen: [for (final said in told) said.id],
              ),
            },
            isDecision: decides,
          ),
          organisationId: organisationId,
        ),
      );
    }

    for (final (i, it) in team.indexed) {
      await count(it, i + 1);
    }
    await Future.wait([for (final it in team) it.phone.sync.updateNow()]);
    await updateAll();
    Future<List<Object>> peopleOn(_Member it) async => [
      for (final answer in IncidentPicture.of(
        await it.phone.stock.incidentChanges(it.id),
      ).answersTo(IncidentQuestion.peopleAffected))
        answer.value,
    ];
    for (final it in members) {
      expect(await peopleOn(it), unorderedEquals([1, 2, 3, 4, 5, 6]));
    }

    await count(chief, 4, decides: true);
    await updateAll();
    for (final it in members) {
      await it.phone.sync.updateNow();
      expect(await peopleOn(it), [4], reason: it.name);
    }
  });

  test('a role that was taken away decides nothing any more', () async {
    final abeba = await join('abeba');
    final dawit = await signIn(
      'dawit',
      code: await office.invite(emailOf('dawit'), role: 'coordinator'),
    );
    members.add(dawit);
    await assign(abeba, incidents.first);
    await note(abeba, incidents.first, 'Water on the road');
    await updateAll();
    await updateAll();
    expect(await notesOn(dawit), hasLength(1));

    // His phone is without internet now, and does not know it.
    await dawit.write(
      NewCommand.incidentChange(
        IncidentChange(
          accountId: dawit.id,
          incidentId: incidents.first,
          answers: const {IncidentQuestion.peopleAffected: IncidentAnswer(0)},
          isDecision: true,
        ),
        organisationId: organisationId,
      ),
    );
    await dawit.write(
      assignmentFor(
        dawit.id,
        incidents.first,
        by: dawit.id,
        organisationId: organisationId,
      ),
    );
    await office.removeMember(dawit.id);
    await dawit.phone.account.signIn(
      email: emailOf('dawit'),
      password: password,
      label: 'dawit',
      invitation: await office.invite(emailOf('dawit'), role: 'volunteer'),
    );
    await updateAll();
    await updateAll();

    expect((await dawit.states()).values.toSet(), {
      (CommandState.refused, CommandRefusal.notAllowed),
    });
    expect(await notesOn(dawit), isEmpty);
    expect(await dawit.phone.stock.assignments(dawit.id), isEmpty);
    expect(await notesOn(chief), abeba.written.keys.toSet());
    expect(await notesOn(abeba), abeba.written.keys.toSet());
  });

  test('a blocked phone gets nothing new, however it tries', () async {
    final abeba = await join('abeba');
    final sara = await join('sara');
    for (final it in [abeba, sara]) {
      await assign(it, incidents.first);
    }
    await note(abeba, incidents.first, 'Water on the road');
    await updateAll();
    await updateAll();
    expect(await notesOn(sara), hasLength(1));

    final old = (await sara.phone.account.load())!;
    await office.block(await sara.phone.phone.deviceId);
    await note(abeba, incidents.first, 'Two children are on the roof');
    await note(sara, incidents.first, 'Written by whoever has the phone');
    await abeba.phone.sync.updateNow();

    for (final fault in LineFault.values) {
      breakOnce(fault);
      await sara.phone.sync.updateNow();
      await repair();
      expect(
        await notesOn(sara),
        hasLength(lessThan(2)),
        reason: 'nothing new, ${fault.name}',
      );
    }
    line.faultOf = (_) => LineFault.none;
    await sara.phone.sync.updateNow();
    expect(await sara.phone.news(), isEmpty);
    expect(await sara.states(), isEmpty);
    expect(await sara.phone.account.load(), isNull);
    expect(await sara.phone.account.wasBlocked(), isTrue);

    // A copy of what the phone had is worth nothing either.
    final copy = HttpSyncServer(
      ServerConnection(server.address),
      keys: ServerKeys(server.id),
    );
    addTearDown(copy.close);
    await expectLater(
      copy.pull(old, organisationId),
      throwsA(
        isA<AccountException>().having(
          (error) => error.problem,
          'problem',
          AccountProblem.deviceRevoked,
        ),
      ),
    );
    await chief.phone.sync.updateNow();
    expect(await notesOn(chief), abeba.written.keys.toSet());
  });

  const firstDay = int.fromEnvironment('FIRST_DAY', defaultValue: 1);
  const days = int.fromEnvironment('DAYS', defaultValue: 2);
  for (var day = firstDay; day < firstDay + days; day++) {
    test('nothing gets lost when everything breaks, day $day', () async {
      final random = Random(day);
      bool chance(double of) => random.nextDouble() < of;
      T one<T>(List<T> of) => of[random.nextInt(of.length)];
      final faults = LineFault.values.toList()
        ..remove(LineFault.none)
        ..remove(LineFault.serverDies);
      var mustDie = false;
      LineFault anything(String path) {
        if (mustDie && path.endsWith('push')) {
          mustDie = false;
          return LineFault.serverDies;
        }
        return chance(0.45) ? one(faults) : LineFault.none;
      }

      final abeba = await join('abeba');
      final dawit = await join('dawit');
      final sara = await join('sara');
      // Abeba works on the first emergency all the time.
      await assign(abeba, incidents.first);
      await chief.phone.sync.updateNow();

      line.faultOf = anything;
      for (var step = 0; step < 120; step++) {
        final by = one(members);
        if (step % 30 == 10) mustDie = true;
        switch (random.nextInt(10)) {
          case < 3:
            await note(by, one(incidents), 'Step $step of ${by.name}');
          case 3:
            await by.write(
              NewCommand.availability(
                accountId: by.id,
                organisationId: organisationId,
                regionId: await areaOf(by),
                lasts: Duration(hours: random.nextInt(8)),
              ),
            );
          case 4:
            await assign(
              one([dawit, sara]),
              one(incidents),
              isOpen: chance(0.7),
            );
          case 5:
            by.wrongBy = one(const [
              Duration.zero,
              Duration(minutes: -12),
              Duration(minutes: 40),
              Duration(hours: 9),
              Duration(days: -2),
              Duration(days: 400),
              Duration(days: -20000),
            ]);
          case 6:
            by.phone.openAgain();
          default:
            await Future.wait([
              for (final it in members)
                if (chance(0.5)) it.phone.sync.updateNow(),
            ]);
        }
        if (!server.isRunning && chance(0.5)) await server.startAgain();
        if (const [40, 60, 80].contains(step)) {
          await repair();
          // Sara moves twice, and Dawit leaves.
          await switch (step) {
            40 => office.setAreas(sara.id, ['region_bole']),
            60 => office.setAreas(sara.id, ['region_arada']),
            _ => office.removeMember(dawit.id),
          };
        }
      }
      for (final fault in LineFault.values) {
        expect(line.happened[fault], isNotNull, reason: fault.name);
      }

      // In the evening the line is good, and somebody sets the clocks.
      line.faultOf = (_) => LineFault.none;
      await server.kill();
      await server.startAgain();
      for (final it in members) {
        it.wrongBy = Duration.zero;
        it.phone.openAgain();
      }
      await updateAll();
      await updateAll();

      final received = <String>{};
      final notes = <String>{};
      for (final it in members) {
        expect(await it.phone.stock.waiting(it.id), isEmpty, reason: it.name);
        final states = await it.states();
        for (final MapEntry(key: id, value: (:command, :at))
            in it.written.entries) {
          final isNote = command.payloadType == PayloadType.incidentChanged;
          final (state, refusal) = states[id] ?? (null, null);
          final reason =
              '${it.name} at $at: ${command.payload} is ${state?.name}, '
              '${refusal?.name}';
          // Only a newer word of the same person takes the place of another one.
          if (isNote) expect(state, isNotNull, reason: reason);
          if (state == null) continue;
          if (state == CommandState.received) {
            received.add(id);
            if (isNote) notes.add(id);
          } else if (isUnknownTime(at) && !isNote) {
            // Nobody knows since when somebody can help.
            expect(refusal, isNot(CommandRefusal.notValid), reason: reason);
          } else {
            // Nobody else may be refused, and only for a good reason.
            expect(refusal, CommandRefusal.notAllowed, reason: reason);
            final isForSomebodyGone = command.payload['assigneeId'] == dawit.id;
            expect(
              isForSomebodyGone ||
                  it == dawit ||
                  it == sara ||
                  isNote && it != chief,
              isTrue,
              reason: reason,
            );
            expect(
              it == abeba && command.payload['incidentId'] == incidents.first,
              isFalse,
              reason: reason,
            );
          }
        }
      }
      expect({
        for (final subject in (await chief.phone.news()).keys)
          if (subject.startsWith('incident/')) subject.split('/')[2],
      }, notes);

      // A new phone gets the same as one that was there all the time.
      for (final it in [chief, abeba, sara]) {
        final fresh = await signIn(it.name);
        await fresh.phone.sync.updateNow();
        expect(
          await fresh.phone.news(),
          await it.phone.news(),
          reason: it.name,
        );
      }
      expect(await dawit.phone.news(), isEmpty);

      // Each one counted once, and nothing that no phone knows about.
      await server.kill();
      final accepted = [
        for (final row in await server.read(
          'SELECT correlation_id AS id FROM audit_events '
          "WHERE action = 'command.accepted' "
          "AND organisation_id = '$organisationId'",
        ))
          row['id']! as String,
      ];
      expect(accepted.toSet(), hasLength(accepted.length));
      expect(accepted.toSet(), received);
    });
  }
}
