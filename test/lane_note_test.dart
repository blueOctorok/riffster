import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/technique.dart';
import 'package:riffster/music/chord_catalog.dart';
import 'package:riffster/music/chord_lane.dart';
import 'package:riffster/music/lane_marks.dart';

void main() {
  test('a note and a rest sit on the lane with the chords', () {
    final g = chordBlocks.firstWhere((item) => item.label == 'G');
    final song = songFromLane([
      LaneChord(g),
      LaneNote(string: 6, fret: 3, durationMs: 500),
      LaneRest(durationMs: 500),
      LaneNote(
        string: 6,
        fret: 5,
        durationMs: 250,
        technique: const Technique(attack: Attack.hammerOn),
      ),
    ], tempoBpm: 90);

    expect(song.tempoBpm, 90);
    expect(song.title, 'G · 6:3 · 6:5');
    // 500 of lead, then the chord's own two seconds.
    final single = song.notes.firstWhere((note) => note.timeMs == 2500);
    expect(single.fret, 3);
    expect(single.midi, 43);
    final hammer = song.notes.last;
    expect(hammer.timeMs, single.timeMs + 500 + 500);
    expect(hammer.technique?.attack, Attack.hammerOn);
  });

  test('a hammer chip is offered only after a lower note on that string', () {
    final lane = [
      LaneNote(string: 3, fret: 0),
      LaneRest(durationMs: 200),
      LaneNote(string: 3, fret: 2),
      LaneNote(string: 2, fret: 1),
    ];

    expect(chipsForLane(lane, 0), isNot(contains(LaneChip.hammer)));
    expect(chipsForLane(lane, 0), isNot(contains(LaneChip.bend)));
    expect(chipsForLane(lane, 2), contains(LaneChip.hammer));
    expect(chipsForLane(lane, 2), contains(LaneChip.bend));
    expect(chipsForLane(lane, 2), isNot(contains(LaneChip.pull)));
    expect(chipsForLane(lane, 3), isNot(contains(LaneChip.hammer)));
  });

  test('a quarter, an eighth, and a sixteenth follow the tempo', () {
    expect(LaneValue.quarter.msAt(60), 1000);
    expect(LaneValue.eighth.msAt(60), 500);
    expect(LaneValue.sixteenth.msAt(120), 125);
  });
}
