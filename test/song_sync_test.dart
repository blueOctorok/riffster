import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/account/song_sync.dart';
import 'package:riffster/data/library_item.dart';
import 'package:riffster/data/library_store.dart';
import 'package:riffster/data/song_file.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/widgets/shell/app_area.dart';

import 'support/fake_account.dart';
import 'support/fake_cloud.dart';
import 'support/open_app.dart';

// The player's songs follow the login. The account here is a map in
// memory, so nothing in this file reaches the network.

const _email = 'player@example.com';

TabSong _song(String title, {Instrument instrument = Instrument.bass}) {
  return TabSong(
    title: title,
    tempoBpm: 90,
    instrument: instrument,
    notes: [
      TabNote(
        timeMs: 0,
        string: 1,
        fret: 0,
        durationMs: 500,
        midi: instrument.openStringMidi.first,
      ),
    ],
  ).withCommonTimeBars();
}

List<String> _yours(LibraryStore library) {
  return [
    for (final item in library.items)
      if (item.source == SongSource.yours) item.id,
  ];
}

void main() {
  late LibraryStore library;
  late FakeAccount account;
  late FakeCloud cloud;
  late SongSync sync;

  setUp(() {
    library = LibraryStore.inMemory();
    account = FakeAccount(email: _email);
    cloud = FakeCloud();
    sync = SongSync(library: library, account: account, cloud: cloud);
  });

  test('a song saved signed out waits, and goes up at sign-in', () async {
    await account.signOut();
    library.save(_song('Mine'));

    expect(await sync.run(), isFalse);
    expect(cloud.calls, isEmpty);
    expect(library.outbox.keys, ['mine-bass']);

    await account.checkCode(_email, FakeAccount.code);
    await sync.run();
    expect(cloud.songs.keys, ['mine-bass']);
    expect(library.outbox, isEmpty);
    // What went up is the song, whole.
    final sent = await cloud.bodies(['mine-bass']);
    expect(songFromJson(sent.single)?.title, 'Mine');
  });

  test('with no network a save stays in the outbox, through a restart '
      'too', () async {
    final folder = Directory.systemTemp.createTempSync('riffster-sync');
    addTearDown(() => folder.deleteSync(recursive: true));
    final first = await LibraryStore.openIn(folder);
    cloud.offline = true;

    await first.save(_song('Mine'));
    await SongSync(library: first, account: account, cloud: cloud).run();
    expect(first.outbox.keys, ['mine-bass']);
    expect(cloud.songs, isEmpty);

    // The app closes and opens again, and now there is a network.
    final second = await LibraryStore.openIn(folder);
    expect(second.outbox.keys, ['mine-bass']);
    expect(_yours(second), ['mine-bass']);
    cloud.offline = false;
    await SongSync(library: second, account: account, cloud: cloud).run();
    expect(cloud.songs.keys, ['mine-bass']);

    final third = await LibraryStore.openIn(folder);
    expect(third.outbox, isEmpty);
  });

  test('a new machine gets every song the account has, for both '
      'instruments', () async {
    final folder = Directory.systemTemp.createTempSync('riffster-sync');
    addTearDown(() => folder.deleteSync(recursive: true));
    final fresh = await LibraryStore.openIn(folder);
    cloud.seed('four-bass', songToJson(_song('Four')));
    cloud.seed(
      'six-guitar',
      songToJson(_song('Six', instrument: Instrument.guitar)),
    );

    final arrived = await SongSync(
      library: fresh,
      account: account,
      cloud: cloud,
    ).run();

    expect(arrived, isTrue);
    expect(_yours(fresh), ['four-bass', 'six-guitar']);
    // What came from the account is not sent back to it.
    expect(fresh.outbox, isEmpty);
    expect(cloud.calls.where((call) => call.startsWith('put')), isEmpty);
    // It is on disk, so the next launch has it with no network.
    expect(_yours(await LibraryStore.openIn(folder)), [
      'four-bass',
      'six-guitar',
    ]);
  });

  test('a run with nothing new says so, and fetches no songs', () async {
    library.save(_song('Mine'));
    await sync.run();
    cloud.calls.clear();

    expect(await sync.run(), isFalse);
    expect(cloud.calls, ['ids']);
  });

  test('a song removed signed in leaves the account', () async {
    library.save(_song('Mine'));
    await sync.run();

    library.remove(library.items.first);
    await sync.run();

    expect(cloud.songs, isEmpty);
    expect(_yours(library), isEmpty);
    expect(library.outbox, isEmpty);
  });

  test('a song removed signed out comes back at the next sign-in', () async {
    library.save(_song('Mine'));
    await sync.run();
    await account.signOut();

    library.remove(library.items.first, keepOnAccount: true);
    expect(_yours(library), isEmpty);
    expect(library.outbox, isEmpty);

    await account.checkCode(_email, FakeAccount.code);
    expect(await sync.run(), isTrue);
    expect(_yours(library), ['mine-bass']);
    expect(cloud.songs.keys, ['mine-bass']);
  });

  test('a song never sent and then removed signed out is just gone', () async {
    await account.signOut();
    library.save(_song('Mine'));
    library.remove(library.items.first, keepOnAccount: true);

    await account.checkCode(_email, FakeAccount.code);
    await sync.run();
    expect(cloud.songs, isEmpty);
    expect(cloud.calls, ['ids']);
  });

  test('a removal that has not gone through is not fetched back', () {
    library.save(_song('Mine'));
    library.remove(library.items.first);

    // The account still has it, and has one this machine never saw.
    expect(library.missing(['mine-bass', 'other-bass']), ['other-bass']);
  });

  test('one song the server will not take does not hold up the rest', () async {
    library.save(_song('Bad'));
    library.save(_song('Good'));
    cloud.refused.add('bad-bass');

    await sync.run();

    expect(cloud.songs.keys, ['good-bass']);
    expect(library.outbox.keys, ['bad-bass']);
  });

  test('a song saved again while it was being sent goes up again', () async {
    final slow = _SavesDuringPut(() => library.save(_song('Mine')));
    final first = _song('Mine');
    library.save(first);

    await SongSync(library: library, account: account, cloud: slow).run();

    // The newer one landed while the older was on its way, so the id
    // is still waiting. Marking the older one sent must not clear it.
    expect(library.outbox.keys, ['mine-bass']);
    expect(library.outbox['mine-bass'], isNot(same(first)));
  });

  test('two runs asked for at once go one after the other', () async {
    library.save(_song('Mine'));

    await (sync.run(), sync.run()).wait;

    expect(cloud.calls, ['put mine-bass', 'ids', 'ids']);
  });

  test('a damaged outbox file is an empty outbox', () async {
    final folder = Directory.systemTemp.createTempSync('riffster-sync');
    addTearDown(() => folder.deleteSync(recursive: true));
    for (final damaged in ['not json', '{"a": 1}', '[1, null]']) {
      File('${folder.path}/pending.json').writeAsStringSync(damaged);
      final opened = await LibraryStore.openIn(folder);
      expect(opened.outbox, isEmpty, reason: damaged);
      expect(_yours(opened), isEmpty, reason: damaged);
    }
  });

  // The same rule as instrument_rule_test.dart, for the door a login
  // opens: both instruments' songs come down, and each shows only on
  // its own side.
  for (final (:mine, :other) in const [
    (mine: Instrument.bass, other: Instrument.guitar),
    (mine: Instrument.guitar, other: Instrument.bass),
  ]) {
    testWidgets('signing in on ${mine.label.toLowerCase()} brings both '
        "instruments' songs, and shows only its own", (tester) async {
      await account.signOut();
      cloud.seed(
        'mine-${mine.name}',
        songToJson(_song('Mine', instrument: mine)),
      );
      cloud.seed(
        'theirs-${other.name}',
        songToJson(_song('Theirs', instrument: other)),
      );
      await openApp(
        tester,
        instrument: mine,
        area: AppArea.library,
        library: library,
        account: account,
        cloud: cloud,
      );
      expect(find.text('Mine'), findsNothing);

      await account.checkCode(_email, FakeAccount.code);
      await tester.pumpAndSettle();

      expect(_yours(library), hasLength(2));
      expect(find.text('Mine'), findsOneWidget);
      expect(find.text('Theirs'), findsNothing);

      await tester.tap(find.byKey(Key('instrument-${other.name}')));
      await tester.pumpAndSettle();
      expect(find.text('Mine'), findsNothing);
      expect(find.text('Theirs'), findsOneWidget);
    });
  }

  testWidgets('a launch that is already signed in fetches the songs', (
    tester,
  ) async {
    cloud.seed('four-bass', songToJson(_song('Four')));
    await openApp(
      tester,
      instrument: Instrument.bass,
      area: AppArea.library,
      library: library,
      account: account,
      cloud: cloud,
    );

    expect(find.text('Four'), findsOneWidget);
  });

  testWidgets('a song saved in Build goes to the account, and removing it '
      'takes it off', (tester) async {
    await openApp(
      tester,
      instrument: Instrument.bass,
      area: AppArea.build,
      library: library,
      account: account,
      cloud: cloud,
    );
    await press(tester, find.byKey(const Key('build-notes')));
    await press(tester, find.byKey(const Key('neck-4-3')));
    await tester.enterText(find.byKey(const Key('build-name')), 'Built');
    await tester.pump();
    await press(tester, find.byKey(const Key('build-save')));
    await tester.pumpAndSettle();
    expect(cloud.songs.keys, ['built-bass']);

    await goTo(tester, AppArea.library);
    await press(tester, find.byKey(const Key('remove-built-bass')));
    await tester.pumpAndSettle();
    expect(find.text('Built'), findsNothing);
    expect(cloud.songs, isEmpty);
  });

  testWidgets('removing a song signed out leaves the account alone', (
    tester,
  ) async {
    // The launch brings the song down, and then they sign out. The
    // sync made in setUp is not used in a widget test: its first
    // future was made outside the test's pretend clock, and waiting
    // on it from inside would never finish.
    cloud.seed('mine-bass', songToJson(_song('Mine')));
    await openApp(
      tester,
      instrument: Instrument.bass,
      area: AppArea.library,
      library: library,
      account: account,
      cloud: cloud,
    );
    expect(find.text('Mine'), findsOneWidget);
    await account.signOut();
    await tester.pumpAndSettle();

    await press(tester, find.byKey(const Key('remove-mine-bass')));
    await tester.pumpAndSettle();

    expect(find.text('Mine'), findsNothing);
    expect(cloud.songs.keys, ['mine-bass']);
    expect(library.outbox, isEmpty);
  });
}

/// An account that takes its time: [during] runs in the middle of
/// every put, the way a player's click can.
class _SavesDuringPut extends FakeCloud {
  _SavesDuringPut(this.during);

  final VoidCallback during;

  @override
  Future<void> put(String id, Object body) async {
    during();
    await super.put(id, body);
  }
}
