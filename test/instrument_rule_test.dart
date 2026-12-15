import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/library_item.dart';
import 'package:riffster/data/library_store.dart';
import 'package:riffster/import/part_choices.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/music/create_riff.dart';
import 'package:riffster/music/instrument_rule.dart';
import 'package:riffster/music/melody_on_bass.dart';
import 'package:riffster/music/song_level.dart';
import 'package:riffster/widgets/shell/app_area.dart';

import 'support/open_app.dart';
import 'support/sample_score.dart';

// A bass song is a bass song and a guitar song is a guitar song. Each
// way a song can reach the stage is held to that here, in both
// directions. Two doors are tested beside the code they belong to:
// a text tab in text_tab_test.dart and paste_tab_test.dart, and a
// MusicXML part with no tab in musicxml_test.dart.

const _bothWays = [
  (mine: Instrument.bass, other: Instrument.guitar),
  (mine: Instrument.guitar, other: Instrument.bass),
];

TabSong _songFor(Instrument instrument, String title) {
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

const _ask = CreateAsk(
  kind: CreateKind.riff,
  keyName: 'E',
  tempoBpm: 100,
  level: SongLevel.easy,
  bars: 1,
  feel: BandFeel.rock,
  techniques: {},
  words: '',
);

void main() {
  test('the stage takes a song only for the instrument in hand', () {
    final bass = _songFor(Instrument.bass, 'Four');
    final guitar = _songFor(Instrument.guitar, 'Six');

    expect(notForThisInstrument(bass, playing: Instrument.bass), isNull);
    expect(notForThisInstrument(guitar, playing: Instrument.guitar), isNull);
    expect(
      notForThisInstrument(bass, playing: Instrument.guitar),
      'A bass song · switch to Bass to play it',
    );
    expect(
      notForThisInstrument(guitar, playing: Instrument.bass),
      'A guitar song · switch to Guitar to play it',
    );
  });

  for (final (:mine, :other) in _bothWays) {
    final name = mine.label.toLowerCase();

    test('a file on $name: no part comes out as a ${other.label} song', () {
      final score = sampleScore();
      for (final choice in partChoicesFor(mine, score.tracks)) {
        final track = choice.track;
        if (track.instrument == other) {
          // Never as it is written. That would be the other staff.
          expect(choice.use, isNot(PartUse.written), reason: track.name);
        }
        final song = switch (choice.use) {
          PartUse.written => score.toSong(track, fallbackTitle: 'File'),
          PartUse.melody => score.toMelodyOnBass(
            track,
            fallbackTitle: 'File',
            register: Register.low,
          ),
          PartUse.unavailable => null,
        };
        if (song != null) {
          expect(song.instrument, mine, reason: track.name);
        }
      }
    });

    test('Create on $name asks for a $name line, and takes no other', () {
      final prompt = createPrompt(_ask, instrument: mine);
      final range = mine == Instrument.bass ? ('E1', 'D#4') : ('E2', 'C6');

      expect(prompt, contains('Write an original $name riff'));
      expect(prompt, contains('${mine.stringCount}-string $name'));
      expect(prompt, contains('from ${range.$1} up to ${range.$2}'));
      expect(prompt, isNot(contains(other.label.toLowerCase())));

      // One note the other instrument has and this one does not.
      final offTheNeck = mine == Instrument.bass ? 'E5' : 'E1';
      final refused = checkCreateReply(
        'FEEL rock\nCHORDS E5\nRIFF\n$offTheNeck:4',
        instrument: mine,
        tempoBpm: 100,
        level: SongLevel.easy,
      );
      expect(refused.song, isNull);
      expect(refused.problem, contains('$name neck'));
    });

    testWidgets('the Library on $name lists and opens only $name songs', (
      tester,
    ) async {
      final library = LibraryStore.inMemory();
      library.save(_songFor(mine, 'Mine'));
      library.save(_songFor(other, 'Theirs'));
      await openApp(
        tester,
        instrument: mine,
        area: AppArea.library,
        library: library,
      );

      expect(find.text('Mine'), findsOneWidget);
      expect(find.text('Theirs'), findsNothing);
      for (final item in library.items) {
        final card = find.byKey(Key('library-${item.id}'));
        expect(
          card,
          item.song.instrument == mine ? findsOneWidget : findsNothing,
          reason: item.id,
        );
      }

      await press(tester, find.byKey(Key('library-mine-${mine.name}')));
      await tester.pumpAndSettle();
      expect(stageOf(tester).run.song.instrument, mine);
    });

    testWidgets('a song built on $name is kept, listed, and edited only '
        'there', (tester) async {
      final library = LibraryStore.inMemory();
      await openApp(
        tester,
        instrument: mine,
        area: AppArea.build,
        library: library,
      );
      await press(tester, find.byKey(const Key('build-notes')));
      await press(tester, find.byKey(Key('neck-${mine.stringCount}-3')));
      await tester.enterText(find.byKey(const Key('build-name')), 'Built');
      await tester.pump();
      await press(tester, find.byKey(const Key('build-save')));

      final kept = library.items.firstWhere(
        (item) => item.source == SongSource.yours,
      );
      expect(kept.song.instrument, mine);
      final edit = find.byKey(Key('edit-built-${mine.name}'));

      // With the other instrument in hand it is nowhere: not on the
      // lane, not in the Library, and not offered for editing.
      await tester.tap(find.byKey(Key('instrument-${other.name}')));
      await tester.pumpAndSettle();
      expect(stageOf(tester).run.song.instrument, other);
      expect(stageOf(tester).run.song.notes, isEmpty);
      await goTo(tester, AppArea.library);
      expect(find.text('Built'), findsNothing);
      expect(edit, findsNothing);

      await tester.tap(find.byKey(Key('instrument-${mine.name}')));
      await tester.pumpAndSettle();
      expect(find.text('Built'), findsOneWidget);
      expect(edit, findsOneWidget);
    });
  }

  testWidgets('a melody moved onto the bass is a bass song, and never '
      'shows on guitar', (tester) async {
    final score = sampleScore();
    final lead = score.tracks.firstWhere((t) => t.name == 'Lead guitar');
    final melody = score.toMelodyOnBass(
      lead,
      fallbackTitle: 'File',
      register: Register.low,
    );
    final library = LibraryStore.inMemory()..save(melody);
    await openApp(
      tester,
      instrument: Instrument.guitar,
      area: AppArea.library,
      library: library,
    );

    expect(melody.instrument, Instrument.bass);
    expect(find.text(melody.title), findsNothing);

    await tester.tap(find.byKey(const Key('instrument-bass')));
    await tester.pumpAndSettle();
    expect(find.text(melody.title), findsOneWidget);
  });
}
