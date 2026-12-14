import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/library_item.dart';
import 'package:riffster/data/library_store.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/widgets/shell/app_area.dart';

import 'support/open_app.dart';

void main() {
  testWidgets('a built song is named, kept, and opens again from the Library', (
    tester,
  ) async {
    final library = LibraryStore.inMemory();
    await openApp(tester, area: AppArea.build, library: library);

    // Nothing to keep yet.
    FilledButton save() =>
        tester.widget<FilledButton>(find.byKey(const Key('build-save')));
    expect(save().onPressed, isNull);

    await press(tester, find.byKey(const Key('build-notes')));
    await press(tester, find.byKey(const Key('neck-6-3')));
    await press(tester, find.byKey(const Key('neck-6-5')));
    // A lane with no name still cannot be kept.
    expect(save().onPressed, isNull);

    await tester.enterText(find.byKey(const Key('build-name')), 'My riff');
    await tester.pump();
    expect(stageOf(tester).run.song.title, 'My riff');
    await press(tester, find.byKey(const Key('lane-tempo-100')));
    await press(tester, find.byKey(const Key('build-save')));

    final kept = library.items.firstWhere(
      (item) => item.source == SongSource.yours,
    );
    expect(kept.song.title, 'My riff');
    expect(kept.song.tempoBpm, 100);
    expect(kept.song.notes.map((note) => note.fret), [3, 5]);
    expect(kept.song.bars, hasLength(1));
    expect(find.text('Saved'), findsOneWidget);

    // Another note, and it can be saved again.
    await press(tester, find.byKey(const Key('neck-6-7')));
    expect(find.text('Saved'), findsNothing);

    // Start the lane over, then bring the kept song back from its card.
    await tester.tap(find.byKey(const Key('instrument-bass')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('instrument-guitar')));
    await tester.pumpAndSettle();
    await goTo(tester, AppArea.library);
    await press(tester, find.byKey(const Key('edit-my-riff-guitar')));
    await tester.pumpAndSettle();

    final song = stageOf(tester).run.song;
    expect(song.title, 'My riff');
    expect(song.tempoBpm, 100);
    expect(song.notes.map((note) => note.fret), [3, 5]);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('build-name')))
          .controller!
          .text,
      'My riff',
    );
  });

  testWidgets('Edit is offered only for a song the lane can hold', (
    tester,
  ) async {
    final library = LibraryStore.inMemory();
    TabSong song(String title, List<TabNote> notes) {
      return TabSong(
        title: title,
        tempoBpm: 60,
        notes: notes,
      ).withCommonTimeBars();
    }

    library.save(
      song('One at a time', const [
        TabNote(timeMs: 0, string: 1, fret: 0, durationMs: 500, midi: 64),
      ]),
    );
    library.save(
      song('Odd stack', const [
        TabNote(timeMs: 0, string: 1, fret: 9, durationMs: 500, midi: 73),
        TabNote(timeMs: 0, string: 2, fret: 1, durationMs: 500, midi: 60),
      ]),
    );
    await openApp(tester, area: AppArea.library, library: library);

    expect(find.byKey(const Key('edit-one-at-a-time-guitar')), findsOneWidget);
    expect(find.byKey(const Key('edit-odd-stack-guitar')), findsNothing);
    // A song that came with the app is not the player's to change.
    expect(find.byKey(const Key('edit-low-road-guitar')), findsNothing);
  });

  testWidgets('a bass builds from patterns and its own four strings', (
    tester,
  ) async {
    final library = LibraryStore.inMemory();
    await openApp(
      tester,
      instrument: Instrument.bass,
      area: AppArea.build,
      library: library,
    );

    // No chord book on a bass.
    expect(find.text('Patterns'), findsOneWidget);
    expect(find.byKey(const Key('chord-block-open-G')), findsNothing);
    expect(find.text('Drop a chord here'), findsNothing);

    await press(tester, find.byKey(const Key('root-A')));
    await press(tester, find.byKey(const Key('bass-minor')));
    await press(tester, find.byKey(const Key('bass-pattern-arpeggio')));

    var song = stageOf(tester).run.song;
    expect(song.instrument, Instrument.bass);
    expect(song.bars, hasLength(1));
    // A minor: A, C, E, A.
    expect(song.notes.map((note) => note.midi % 12), [9, 0, 4, 9]);

    await press(tester, find.byKey(const Key('build-notes')));
    expect(find.byKey(const Key('neck-4-0')), findsOneWidget);
    expect(find.byKey(const Key('neck-5-0')), findsNothing);
    await press(tester, find.byKey(const Key('neck-4-0')));
    song = stageOf(tester).run.song;
    // The open low E of a bass, not of a guitar.
    expect(song.notes.last.midi, 28);
    expect(song.bars, hasLength(2));

    // A band behind it: a feel, and the chords typed.
    await press(tester, find.byKey(const Key('build-feel-funk')));
    await tester.enterText(find.byKey(const Key('build-chords')), 'Am | Hm');
    await tester.pump();
    expect(find.text('Not a chord the band knows: Hm'), findsOneWidget);
    expect(stageOf(tester).run.song.band, isNull);
    await tester.enterText(find.byKey(const Key('build-chords')), 'Am | E');
    await tester.pump();
    expect(find.byKey(const Key('build-chart-problem')), findsNothing);

    await tester.enterText(find.byKey(const Key('build-name')), 'Low line');
    await tester.pump();
    await press(tester, find.byKey(const Key('build-save')));

    final kept = library.items.firstWhere(
      (item) => item.source == SongSource.yours,
    );
    expect(kept.id, 'low-line-bass');
    expect(kept.song.band!.feel, BandFeel.funk);
    expect(kept.song.band!.chords, 'Am | E');
  });

  testWidgets(
    'a bar of three is counted in three, and the loop is whole bars',
    (tester) async {
      await openApp(tester, instrument: Instrument.bass, area: AppArea.build);

      await press(tester, find.byKey(const Key('lane-beats-3')));
      await press(tester, find.byKey(const Key('bass-pattern-rootNotes')));
      await press(tester, find.byKey(const Key('bass-pattern-rootNotes')));

      final run = stageOf(tester).run;
      expect(run.song.bars.map((bar) => bar.beats), [3, 3]);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
      await tester.pump();
      expect(run.loop!.startMs, run.song.bars.first.startMs);
      expect(run.loop!.endMs, run.song.bars.last.endMs);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(run.countIn!.beats, 3);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
    },
  );

  testWidgets('typing a name does not play, restart, or loop the lane', (
    tester,
  ) async {
    await openApp(tester, area: AppArea.build);
    await press(tester, find.byKey(const Key('build-notes')));
    await press(tester, find.byKey(const Key('neck-6-3')));
    final run = stageOf(tester).run;

    await press(tester, find.byKey(const Key('build-name')));
    for (final key in [
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.keyL,
      LogicalKeyboardKey.keyR,
    ]) {
      await tester.sendKeyEvent(key, character: key.keyLabel.toLowerCase());
      await tester.pump();
    }

    expect(run.playing, isFalse);
    expect(run.loop, isNull);
  });

  testWidgets('a lane does not follow the player to the other instrument', (
    tester,
  ) async {
    await openApp(tester, area: AppArea.build);
    await press(tester, find.byKey(const Key('build-notes')));
    await press(tester, find.byKey(const Key('neck-6-3')));
    expect(stageOf(tester).run.timeline.moments, hasLength(1));

    await tester.tap(find.byKey(const Key('instrument-bass')));
    await tester.pumpAndSettle();

    // Still in Build, on a bass, with an empty lane.
    final song = stageOf(tester).run.song;
    expect(song.instrument, Instrument.bass);
    expect(song.notes, isEmpty);
    expect(find.text('Patterns'), findsOneWidget);
  });
}
