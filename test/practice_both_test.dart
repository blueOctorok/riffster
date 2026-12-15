import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/models/technique.dart';
import 'package:riffster/music/chord_course.dart';
import 'package:riffster/music/drill_line.dart';
import 'package:riffster/music/find_note.dart';
import 'package:riffster/music/place_on_neck.dart';
import 'package:riffster/music/scale_line.dart';
import 'package:riffster/music/technique_line.dart';
import 'package:riffster/widgets/practice/drill_choices.dart';
import 'package:riffster/widgets/shell/app_area.dart';

import 'support/open_app.dart';

// Every Practice page and every option on it, on bass and on guitar.
// A line has to have notes, every note has to be a real place on that
// neck, the bars have to add up, and a technique has to be one the
// hand can do where it is written.

/// What is wrong with [song] as a line for [instrument]. Empty when
/// it can be played.
List<String> _problems(TabSong song, Instrument instrument) {
  final problems = <String>[];
  if (song.instrument != instrument) {
    problems.add('written for ${song.instrument.label}');
  }
  if (song.notes.isEmpty) problems.add('no notes');

  final open = instrument.openStringMidi;
  for (final note in song.notes) {
    final onAString = note.string >= 1 && note.string <= open.length;
    if (!onAString) {
      problems.add('string ${note.string} at ${note.timeMs} ms');
      continue;
    }
    if (note.fret < 0 || note.fret > 24) {
      problems.add('fret ${note.fret} at ${note.timeMs} ms');
    }
    if (open[note.string - 1] + note.fret != note.midi) {
      problems.add('pitch ${note.midi} is not where it is written');
    }
  }

  if (song.bars.isEmpty) {
    problems.add('no bars');
  } else {
    final beatMs = 60000 / song.tempoBpm;
    for (var bar = 0; bar < song.bars.length; bar++) {
      final SongBar(:startMs, :endMs, :beats) = song.bars[bar];
      // A bar is rounded to a millisecond at each end.
      if ((endMs - startMs - beats * beatMs).abs() > 1) {
        problems.add('bar ${bar + 1} is ${endMs - startMs} ms');
      }
      if (bar > 0 && startMs != song.bars[bar - 1].endMs) {
        problems.add('a gap before bar ${bar + 1}');
      }
    }
    final from = song.bars.first.startMs;
    final to = song.bars.last.endMs;
    if (song.notes.any((note) => note.timeMs < from || note.timeMs >= to)) {
      problems.add('a note outside the bars');
    }
    // No empty bars trailing off the end.
    if (song.notes.every((note) => note.timeMs < song.bars.last.startMs)) {
      problems.add('the last bar is empty');
    }
  }

  problems.addAll(_techniqueProblems(song.notes));
  return problems;
}

List<String> _techniqueProblems(List<TabNote> notes) {
  final problems = <String>[];
  for (var i = 0; i < notes.length; i++) {
    final note = notes[i];
    final technique = note.technique;
    if (technique == null) continue;
    if (technique.needsAFret && note.fret == 0) {
      problems.add('a bend or vibrato on an open string');
    }
    if (!technique.staysOnTheString) continue;
    // The note it comes from is the last one before it on that string.
    TabNote? from;
    for (var before = i - 1; before >= 0 && from == null; before--) {
      if (notes[before].string == note.string) from = notes[before];
    }
    if (from == null) {
      problems.add('a ${technique.attack.name} from nowhere');
      continue;
    }
    final rise = note.fret - from.fret;
    final right = switch (technique.attack) {
      Attack.hammerOn => rise > 0,
      Attack.pullOff => rise < 0,
      Attack.legatoSlide || Attack.shiftSlide => rise != 0,
      Attack.picked || Attack.tap => true,
    };
    if (!right) problems.add('a ${technique.attack.name} going the wrong way');
  }
  return problems;
}

void main() {
  for (final instrument in Instrument.values) {
    final name = instrument.label.toLowerCase();

    test('every scale and arpeggio plays on $name', () {
      for (final kind in LineKind.values) {
        final song = practiceLine(instrument: instrument, kind: kind);
        expect(_problems(song, instrument), isEmpty, reason: kind.name);
        // Out to the twelfth fret and no further.
        expect(
          song.notes.every((note) => note.fret <= neckTopFret),
          isTrue,
          reason: kind.name,
        );
      }
    });

    test('every drill, key, length, note value, and level plays on $name', () {
      for (final kind in DrillKind.values) {
        for (var pitchClass = 0; pitchClass < 12; pitchClass++) {
          for (final bars in DrillBars.values) {
            for (final value in NoteValue.values) {
              for (final level in DrillLevel.values) {
                final song = practiceDrill(
                  instrument: instrument,
                  pitchClass: pitchClass,
                  kind: kind,
                  bars: bars,
                  value: value,
                  level: level,
                );
                final what =
                    '${kind.name} in ${pitchNames[pitchClass]}, '
                    '${bars.label}, ${value.label}, ${level.label}';
                expect(_problems(song, instrument), isEmpty, reason: what);
                expect(song.bars, hasLength(bars.bars), reason: what);
              }
            }
          }
        }
      }
    });

    test('every technique plays on $name, alone and all together', () {
      final mixes = [
        for (final kind in TechniqueKind.values) {kind},
        TechniqueKind.values.toSet(),
      ];
      for (final kinds in mixes) {
        for (final level in DrillLevel.values) {
          final song = techniqueLine(
            instrument: instrument,
            kinds: kinds,
            level: level,
          );
          final what = '${kinds.map((kind) => kind.name)} at ${level.label}';
          expect(_problems(song, instrument), isEmpty, reason: what);
        }
      }
    });

    test('Find the note asks only for notes $name has', () {
      final range = placedRange(instrument);
      final anywhere = FindNote(instrument: instrument);
      final exact = FindNote(instrument: instrument)..setExact(true);
      for (var asked = 0; asked < 200; asked++) {
        expect(anywhere.asked, inInclusiveRange(0, 11));
        expect(exact.asked, inInclusiveRange(range.lowest, range.highest));
        // The right answer moves each of them on to the next question.
        anywhere.play(anywhere.asked);
        exact.play(exact.asked);
      }
      expect(anywhere.found, 200);
      expect(exact.found, 200);
    });

    testWidgets('every Practice page and chip puts a $name line on the '
        'stage', (tester) async {
      await openApp(tester, instrument: instrument, area: AppArea.practice);

      Future<void> pressEach(Iterable<String> keys) async {
        for (final key in keys) {
          await press(tester, find.byKey(Key(key)));
          final song = stageOf(tester).run.song;
          expect(_problems(song, instrument), isEmpty, reason: key);
          expect(tester.takeException(), isNull, reason: key);
        }
      }

      await pressEach([
        for (final kind in LineKind.values) 'line-${kind.name}',
      ]);

      await press(tester, find.byKey(const Key('practice-drills')));
      await pressEach([
        for (final root in pitchNames) 'root-$root',
        for (final kind in DrillKind.values) 'drill-${kind.name}',
        for (final bars in DrillBars.values) 'bars-${bars.bars}',
        for (final value in NoteValue.values) 'value-${value.name}',
        for (final level in DrillLevel.values) 'level-${level.name}',
      ]);

      await press(tester, find.byKey(const Key('practice-techniques')));
      await pressEach([
        for (final kind in TechniqueKind.values) 'technique-${kind.name}',
        for (final level in DrillLevel.values) 'technique-level-${level.name}',
      ]);

      // Find has no stage. It names a note and listens.
      await press(tester, find.byKey(const Key('practice-find')));
      expect(find.byKey(const Key('staff')), findsNothing);
      expect(find.byKey(const Key('find-asked')), findsOneWidget);
      await press(tester, find.byKey(const Key('find-exact')));
      expect(tester.takeException(), isNull);
    });
  }

  test('every step of the chord course plays on guitar', () {
    for (final song in chordCourse) {
      expect(_problems(song, Instrument.guitar), isEmpty, reason: song.title);
    }
  });

  testWidgets('Chords is a guitar page: a chip for each grip, in order', (
    tester,
  ) async {
    await openApp(tester, area: AppArea.practice);
    await press(tester, find.byKey(const Key('practice-chords')));

    for (var step = 0; step < chordCourse.length; step++) {
      await press(tester, find.byKey(Key('chord-step-$step')));
      final song = stageOf(tester).run.song;
      expect(song.title, chordCourse[step].title);
      expect(_problems(song, Instrument.guitar), isEmpty, reason: song.title);
      expect(tester.takeException(), isNull, reason: song.title);
    }
    // The course ends on the change that uses what came before it.
    expect(stageOf(tester).run.song.title, 'G · D · Em · C');

    // A bass has no chord book, so the page goes with the guitar.
    await tester.tap(find.byKey(const Key('instrument-bass')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('practice-chords')), findsNothing);
    expect(stageOf(tester).run.song.instrument, Instrument.bass);
    expect(PracticePage.pagesFor(Instrument.bass), [
      PracticePage.scales,
      PracticePage.drills,
      PracticePage.techniques,
      PracticePage.find,
    ]);
  });
}
