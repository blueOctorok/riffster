import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/library_item.dart';
import 'package:riffster/data/library_store.dart';
import 'package:riffster/music/create_riff.dart';
import 'package:riffster/widgets/shell/app_area.dart';

import 'support/fake_account.dart';
import 'support/fake_create.dart';
import 'support/open_app.dart';

const _email = 'player@example.com';

/// Two bars the checker keeps, at any level.
const _reply = 'FEEL rock\nCHORDS E5 | A5\nRIFF\nE2:4 | A2:4';
const _moreReply = 'FEEL rock\nCHORDS D5 | G5\nRIFF\nD3:4 | G3:4';

bool _canPress(WidgetTester tester, String key) {
  return tester.widget<ButtonStyleButton>(find.byKey(Key(key))).onPressed !=
      null;
}

String _why(WidgetTester tester, String assist) {
  final tooltip = find.byKey(Key('assist-$assist-why'));
  return tester.widget<Tooltip>(tooltip).message!;
}

Future<void> _pressAndWait(WidgetTester tester, String key) async {
  await press(tester, find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

List<String> _yours(LibraryStore library) {
  return [
    for (final item in library.items)
      if (item.source == SongSource.yours) item.id,
  ];
}

void main() {
  testWidgets('signed out, Create is open and asks for a login first', (
    tester,
  ) async {
    final account = FakeAccount();
    final create = FakeCreate(replies: [_reply], left: 10);
    await openApp(
      tester,
      area: AppArea.create,
      account: account,
      create: create,
    );

    expect(find.text('Sign in to use Create.'), findsOneWidget);
    expect(find.byKey(const Key('create-left')), findsNothing);
    expect(_canPress(tester, 'create-make'), isFalse);
    expect(_canPress(tester, 'assist-more'), isFalse);
    expect(_why(tester, 'more'), 'Sign in to use this.');

    // The button opens the same dialog as the chip on the rail.
    await _pressAndWait(tester, 'create-sign-in');
    await tester.enterText(find.byKey(const Key('account-email')), _email);
    await tester.pump();
    await tester.tap(find.byKey(const Key('account-send')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('account-code')),
      FakeAccount.code,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('account-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to use Create.'), findsNothing);
    expect(find.text('10 generations left this month.'), findsOneWidget);
    expect(_canPress(tester, 'create-make'), isTrue);
    expect(create.requests, isEmpty);
  });

  testWidgets('what the AI writes goes on the stage and into the Library '
      'under a name of its own', (tester) async {
    final library = LibraryStore.inMemory();
    final create = FakeCreate(replies: [_reply, _reply], left: 10);
    await openApp(
      tester,
      area: AppArea.create,
      library: library,
      account: FakeAccount(email: _email),
      create: create,
    );

    await tester.enterText(
      find.byKey(const Key('create-words')),
      'slow and heavy',
    );
    await _pressAndWait(tester, 'create-make');

    // It opens on the stage, and it is kept like any other song.
    expect(stageOf(tester).run.song.title, 'Riff in E');
    expect(_yours(library), ['riff-in-e-guitar']);
    expect(
      create.requests.single.prompt,
      contains('The player said: slow and heavy\n'),
    );

    // The same request again is a second song, not the first one
    // written over.
    await goTo(tester, AppArea.create);
    expect(find.text('9 generations left this month.'), findsOneWidget);
    await _pressAndWait(tester, 'create-make');
    expect(stageOf(tester).run.song.title, 'Riff in E 2');
    expect(_yours(library), ['riff-in-e-guitar', 'riff-in-e-2-guitar']);

    await goTo(tester, AppArea.create);
    expect(find.text('8 generations left this month.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a song is offered at 16 or 32 bars', (tester) async {
    final create = FakeCreate(replies: [_reply], left: 1);
    await openApp(
      tester,
      area: AppArea.create,
      account: FakeAccount(email: _email),
      create: create,
    );
    expect(find.text('1 generation left this month.'), findsOneWidget);
    expect(find.byKey(const Key('create-bars-4')), findsOneWidget);

    await press(tester, find.byKey(const Key('create-song')));
    expect(find.byKey(const Key('create-bars-4')), findsNothing);
    expect(find.byKey(const Key('create-bars-32')), findsOneWidget);

    await _pressAndWait(tester, 'create-make');
    final prompt = create.requests.single.prompt;
    expect(prompt, contains('Write an original guitar song in E.'));
    // Four bars is not a length a song comes in, so it moved to 16.
    expect(prompt, contains('16 bars of 4 beats.'));
    expect(stageOf(tester).run.song.title, 'Song in E');
  });

  testWidgets('when the AI says no, its reason is shown as it wrote it', (
    tester,
  ) async {
    const reason = 'I will not write that, because it is not music.';
    final library = LibraryStore.inMemory();
    final create = FakeCreate(replies: [const CreateFailure(reason)], left: 10);
    await openApp(
      tester,
      area: AppArea.create,
      library: library,
      account: FakeAccount(email: _email),
      create: create,
    );

    await _pressAndWait(tester, 'create-make');

    final message = find.byKey(const Key('create-message'));
    expect(tester.widget<Text>(message).data, reason);
    // Still in Create, with nothing made and nothing spent.
    expect(find.byKey(const Key('create-make')), findsOneWidget);
    expect(_yours(library), isEmpty);
    expect(find.text('10 generations left this month.'), findsOneWidget);
    expect(_canPress(tester, 'create-make'), isTrue);
  });

  testWidgets('Continue adds bars to the open song as a new song', (
    tester,
  ) async {
    final library = LibraryStore.inMemory();
    final create = FakeCreate(replies: [_reply, _moreReply], left: 10);
    await openApp(
      tester,
      area: AppArea.create,
      library: library,
      account: FakeAccount(email: _email),
      create: create,
    );
    await _pressAndWait(tester, 'create-make');
    await goTo(tester, AppArea.create);

    final open = find.byKey(const Key('create-open-song'));
    expect(tester.widget<Text>(open).data, 'Riff in E');
    await press(tester, find.byKey(const Key('create-bars-2')));
    await _pressAndWait(tester, 'assist-more');

    final song = stageOf(tester).run.song;
    expect(song.title, 'Riff in E, continued');
    expect(song.bars, hasLength(4));
    expect(song.notes.map((note) => note.midi), [40, 45, 50, 55]);
    expect(create.requests.last.prompt, contains('Write the next 2 bars'));
    // Both are kept. The first is as it was.
    expect(_yours(library), ['riff-in-e-guitar', 'riff-in-e-continued-guitar']);
    expect(library.items.first.song.bars, hasLength(2));
  });

  testWidgets('Easier writes the open song again as a song of its own', (
    tester,
  ) async {
    final library = LibraryStore.inMemory();
    final create = FakeCreate(
      replies: [
        'FEEL rock\nCHORDS E5 | A5\nRIFF\nE2:1 G2:1 A2:1 B2:1 | A2:2 E2:2',
        _reply,
      ],
      left: 10,
    );
    await openApp(
      tester,
      area: AppArea.create,
      library: library,
      account: FakeAccount(email: _email),
      create: create,
    );
    await _pressAndWait(tester, 'create-make');
    await goTo(tester, AppArea.create);
    await _pressAndWait(tester, 'assist-easier');

    final song = stageOf(tester).run.song;
    expect(song.title, 'Riff in E, easier');
    expect(song.notes, hasLength(2));
    expect(song.bars, hasLength(2));
    expect(_yours(library), ['riff-in-e-guitar', 'riff-in-e-easier-guitar']);
    // The first one still has all six notes.
    expect(library.items.first.song.notes, hasLength(6));
    expect(create.requests.last.prompt, contains('easier to play'));
  });

  testWidgets('Easier in Build opens a new song and leaves the lane alone', (
    tester,
  ) async {
    final library = LibraryStore.inMemory();
    final create = FakeCreate(
      replies: ['FEEL rock\nCHORDS G\nRIFF\nG2:4'],
      left: 10,
    );
    await openApp(
      tester,
      area: AppArea.build,
      library: library,
      account: FakeAccount(email: _email),
      create: create,
    );
    await press(tester, find.byKey(const Key('build-notes')));
    await press(tester, find.byKey(const Key('neck-6-3')));
    await press(tester, find.byKey(const Key('neck-6-5')));
    await _pressAndWait(tester, 'assist-easier');

    // On Songs, under a name of its own, and kept.
    final song = stageOf(tester).run.song;
    expect(song.title, 'Untitled, easier');
    expect(song.notes, hasLength(1));
    expect(_yours(library), ['untitled-easier-guitar']);

    await goTo(tester, AppArea.build);
    expect(stageOf(tester).run.song.notes, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Continue in Build puts the new bars on the end of the lane', (
    tester,
  ) async {
    final library = LibraryStore.inMemory();
    final account = FakeAccount();
    final create = FakeCreate(replies: [_moreReply], left: 10);
    await openApp(
      tester,
      area: AppArea.build,
      library: library,
      account: account,
      create: create,
    );
    expect(_why(tester, 'more'), 'Sign in to use this.');

    await account.checkCode(_email, FakeAccount.code);
    await tester.pump();
    // Nothing on the lane to carry on from.
    expect(_canPress(tester, 'assist-more'), isFalse);
    expect(_why(tester, 'more'), 'This song has no bar lines.');

    await press(tester, find.byKey(const Key('build-notes')));
    await press(tester, find.byKey(const Key('neck-6-3')));
    expect(_why(tester, 'more'), isEmpty);
    await _pressAndWait(tester, 'assist-more');

    final song = stageOf(tester).run.song;
    // One bar of the player's, then the two that were written. The
    // new ones start on the bar line, not after the one quarter note.
    expect(song.bars, hasLength(3));
    expect(song.notes.map((note) => note.midi), [43, 50, 55]);
    expect(song.notes[1].timeMs, song.bars[1].startMs);
    expect(create.requests.single.prompt, contains('Write the next 4 bars'));
    expect(create.requests.single.prompt, contains('Tempo 60.'));
    // The lane is the player's to name and save. Nothing was kept yet.
    expect(_yours(library), isEmpty);

    // In three beats a bar there is nothing riff text can say.
    await press(tester, find.byKey(const Key('lane-beats-3')));
    expect(_why(tester, 'more'), 'This song is not in four beats.');
    expect(tester.takeException(), isNull);
  });
}
