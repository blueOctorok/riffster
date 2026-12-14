import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/music/band.dart';
import 'package:riffster/music/bass_patterns.dart';
import 'package:riffster/music/chord_catalog.dart';
import 'package:riffster/music/chord_lane.dart';
import 'package:riffster/music/lane_chart.dart';
import 'package:riffster/music/lane_draft.dart';
import 'package:riffster/music/place_on_neck.dart';

ChordBlock _card(String label) {
  return chordBlocks.firstWhere((block) => block.label == label);
}

void main() {
  test('a lane gets bar lines from its tempo and its beats', () {
    final lane = [
      LaneChord(_card('G'), durationMs: 4000),
      LaneChord(_card('C'), durationMs: 2000),
    ];

    final four = songFromLane(lane, tempoBpm: 60);
    expect(four.bars.map((bar) => (bar.startMs, bar.endMs, bar.beats)), [
      (500, 4500, 4),
      // The lane stops halfway through this bar. The bar is still whole.
      (4500, 8500, 4),
    ]);

    final three = songFromLane(lane, tempoBpm: 60, beatsPerBar: 3);
    expect(three.bars.map((bar) => (bar.startMs, bar.endMs, bar.beats)), [
      (500, 3500, 3),
      (3500, 6500, 3),
    ]);
    expect(songFromLane(const []).bars, isEmpty);
  });

  test('sixteenths that do not divide evenly still land on the bar lines', () {
    // A sixteenth at 80 is 187.5 ms, kept as 188. Added end to end,
    // sixty-four of them would run 32 ms past the fourth bar line.
    final sixteenth = LaneValue.sixteenth.msAt(80);
    expect(sixteenth, 188);
    final song = songFromLane([
      for (var i = 0; i < 64; i++)
        LaneNote(string: 6, fret: 0, durationMs: sixteenth),
      LaneNote(string: 6, fret: 0, durationMs: sixteenth),
    ], tempoBpm: 80);

    expect(song.bars, hasLength(5));
    expect(song.bars[3].endMs, 500 + 12000);
    expect(song.notes.last.timeMs, song.bars[4].startMs);
  });

  test('a new chord card lasts one bar, and its edge snaps to a sixteenth', () {
    final draft = LaneDraft(instrument: Instrument.guitar);
    draft.drop(LaneDrag.block(_card('G')), 0);
    expect(draft.pieces.single.durationMs, 4000);

    draft.beatsPerBar = 3;
    draft.drop(LaneDrag.block(_card('C')), 1);
    expect(draft.pieces.last.durationMs, 3000);

    // A sixteenth at 60 is 250 ms.
    draft.setDuration(0, 1130);
    expect(draft.pieces.first.durationMs, 1250);
    draft.setDuration(0, 20);
    expect(draft.pieces.first.durationMs, 250);
  });

  test('a tempo change keeps every piece the same number of beats', () {
    final draft = LaneDraft(instrument: Instrument.guitar);
    draft.addNote(6, 3);
    draft.addRest();
    draft.drop(LaneDrag.block(_card('G')), 2);
    expect(draft.pieces.map((piece) => piece.durationMs), [1000, 1000, 4000]);

    draft.tempoBpm = 120;

    expect(draft.pieces.map((piece) => piece.durationMs), [500, 500, 2000]);
    expect(draft.song.tempoBpm, 120);
    // One beat, one beat, and a bar: six beats, so two bars of four.
    expect(draft.song.bars, hasLength(2));
  });

  test('chord cards write the band chart beat by beat', () {
    final lane = [
      LaneChord(_card('G'), durationMs: 4000),
      LaneChord(_card('C'), durationMs: 2000),
      LaneChord(_card('D'), durationMs: 2000),
      // A single note is played over the chord before it.
      LaneNote(string: 1, fret: 2, durationMs: 4000),
    ];

    expect(
      chartFromLane(lane, tempoBpm: 60, beatsPerBar: 4),
      'G | C C D D | D',
    );
    expect(chartFromLane(const [], tempoBpm: 60, beatsPerBar: 4), '');
  });

  test('a sus is root and fifth to the band, and a diminished bar is left '
      'alone', () {
    expect(bandChordFor('Am7'), 'Am7');
    expect(bandChordFor('Asus4'), 'A5');
    expect(bandChordFor('Cadd9'), 'C5');
    expect(bandChordFor('F#7'), 'F#7');

    final lane = [
      LaneChord(_card('Asus2'), durationMs: 4000),
      LaneChord(_card('Ddim'), durationMs: 2000),
      LaneChord(_card('Am'), durationMs: 2000),
    ];
    expect(chartFromLane(lane, tempoBpm: 60, beatsPerBar: 4), 'A5 | -');
  });

  test('every card in the book is something the band can play under', () {
    for (final block in chordBlocks) {
      final chart = chartFromLane(
        [LaneChord(block, durationMs: 4000)],
        tempoBpm: 60,
        beatsPerBar: 4,
      );
      expect(bandChartProblem(chart), isNull, reason: block.label);
    }
  });

  test('a lane of notes takes a typed chart, and a bad one is refused', () {
    final draft = LaneDraft(instrument: Instrument.bass);
    draft.addNote(4, 0);
    draft.feel = BandFeel.funk;

    // Nothing typed yet.
    expect(draft.chartProblem, isNotNull);
    expect(draft.song.band, isNull);

    draft.typedChords = 'Am | Hm';
    expect(draft.chartProblem, 'Not a chord the band knows: Hm');
    expect(draft.song.band, isNull);

    draft.typedChords = 'Am | G | F | E';
    expect(draft.chartProblem, isNull);
    expect(draft.song.band!.feel, BandFeel.funk);
    expect(draft.song.band!.chords, 'Am | G | F | E');
    expect(draft.song.instrument, Instrument.bass);
  });

  test('a kept song opens again as the same lane', () {
    final draft = LaneDraft(instrument: Instrument.guitar);
    draft.tempoBpm = 100;
    draft.beatsPerBar = 3;
    draft.drop(LaneDrag.block(_card('Am')), 0);
    draft.addNote(1, 3);
    draft.addRest();
    draft.name = 'Three';
    draft.feel = BandFeel.waltz;
    final kept = draft.song;

    final again = LaneDraft(instrument: Instrument.guitar);
    again.open(kept, laneFromSong(kept)!);

    expect(again.name, 'Three');
    expect(again.tempoBpm, 100);
    expect(again.beatsPerBar, 3);
    expect(again.feel, BandFeel.waltz);
    expect(again.song.notes.map((note) => (note.timeMs, note.midi)), [
      for (final note in kept.notes) (note.timeMs, note.midi),
    ]);
    expect(again.song.band!.chords, kept.band!.chords);
  });

  test('a lane does not follow the player to the other instrument', () {
    final draft = LaneDraft(instrument: Instrument.guitar);
    draft.drop(LaneDrag.block(_card('G')), 0);
    draft.name = 'Mine';

    draft.startOver(Instrument.bass);

    expect(draft.pieces, isEmpty);
    expect(draft.name, '');
    expect(draft.song.instrument, Instrument.bass);
    expect(draft.canSave, isFalse);
  });

  test('picking a chip does not build the song again', () {
    final draft = LaneDraft(instrument: Instrument.guitar);
    draft.addNote(6, 3);
    final song = draft.song;

    draft.select(0);
    draft.value = LaneValue.eighth;
    draft.showsNotes = true;

    // The same object, so the stage keeps its marks.
    expect(identical(draft.song, song), isTrue);
  });

  test('every bass pattern is one bar, on the neck, from its root', () {
    final range = placedRange(Instrument.bass);
    for (final pattern in BassPattern.values) {
      for (final minor in [false, true]) {
        for (final beats in [3, 4]) {
          for (var pitchClass = 0; pitchClass < 12; pitchClass++) {
            final bar = bassPatternBar(
              pattern,
              pitchClass: pitchClass,
              minor: minor,
              tempoBpm: 100,
              beatsPerBar: beats,
            );
            final reason = '${pattern.name} $pitchClass $minor $beats';
            final song = songFromLane(
              bar,
              tempoBpm: 100,
              instrument: Instrument.bass,
              beatsPerBar: beats,
            );

            expect(song.bars, hasLength(1), reason: reason);
            expect(song.notes.first.midi % 12, pitchClass, reason: reason);
            expect(bar, hasLength(beats * pattern.perBeat), reason: reason);
            for (final note in song.notes) {
              expect(note.midi, inInclusiveRange(range.lowest, range.highest));
              expect(note.string, inInclusiveRange(1, 4), reason: reason);
            }
          }
        }
      }
    }
  });

  test('a minor pattern has a minor third in it', () {
    List<int> stepsOf(BassPattern pattern, {required bool minor}) {
      final song = songFromLane(
        bassPatternBar(
          pattern,
          pitchClass: 9,
          minor: minor,
          tempoBpm: 100,
          beatsPerBar: 4,
        ),
        instrument: Instrument.bass,
      );
      return [for (final note in song.notes) note.midi - song.notes.first.midi];
    }

    expect(stepsOf(BassPattern.arpeggio, minor: false), [0, 4, 7, 12]);
    expect(stepsOf(BassPattern.arpeggio, minor: true), [0, 3, 7, 12]);
    expect(stepsOf(BassPattern.rootAndFifth, minor: true), [0, 7, 0, 7]);
  });
}
