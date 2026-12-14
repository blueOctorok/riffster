import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/music/chord_catalog.dart';
import 'package:riffster/music/chord_course.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/models/technique.dart';
import 'package:riffster/music/chord_book.dart';
import 'package:riffster/music/chord_lane.dart';
import 'package:riffster/music/place_on_neck.dart';
import 'package:riffster/music/riff_text.dart';

/// A lane piece as something two lanes can be compared by.
Object _told(LanePiece piece) {
  return switch (piece) {
    LaneChord(:final block, :final durationMs) => (
      'chord',
      block.label,
      durationMs,
    ),
    LaneNote(:final string, :final fret, :final durationMs, :final technique) =>
      ('note', string, fret, durationMs, technique),
    LaneRest(:final durationMs) => ('rest', durationMs),
  };
}

void main() {
  test('a dropped chord is the same grip the course teaches', () {
    final block = chordBlocks.firstWhere((item) => item.label == 'G');
    final built = songFromLane([LaneChord(block)]);
    final course = chordCourse.firstWhere((song) => song.title == 'G');

    expect(built.title, 'G');
    expect(built.notes.length, course.notes.length);
    expect(built.notes.first.timeMs, course.notes.first.timeMs);
    expect(built.notes.first.finger, course.notes.first.finger);
    expect(built.notes.first.midi, course.notes.first.midi);
  });

  test('the next chord starts when the one before it ends', () {
    final g = chordBlocks.firstWhere((item) => item.label == 'G');
    final c = chordBlocks.firstWhere((item) => item.label == 'C');
    final first = LaneChord(g, durationMs: 1500);
    final built = songFromLane([first, LaneChord(c)]);

    expect(built.title, 'G · C');
    expect(built.notes.first.timeMs, 500);
    expect(built.notes.firstWhere((note) => note.midi == 48).timeMs, 2000);
  });

  test('a finger on the same fret can stay for the next shape', () {
    final em = chordBlocks.firstWhere((item) => item.label == 'Em');
    final e = chordBlocks.firstWhere((item) => item.label == 'E');
    final g = chordBlocks.firstWhere((item) => item.label == 'G');
    final c = chordBlocks.firstWhere((item) => item.label == 'C');

    expect(fingerStays(em.grip, e.grip), isTrue);
    expect(fingerStays(g.grip, c.grip), isFalse);
  });

  test('every card in the book comes back from its song as that grip', () {
    for (final block in chordBlocks) {
      final lane = laneFromSong(songFromLane([LaneChord(block)]));

      expect(lane, hasLength(1), reason: block.label);
      final back = lane!.single as LaneChord;
      // Two cards can hold the same frets under two names.
      expect(back.block.grip.frets, block.grip.frets, reason: block.label);
      expect(back.durationMs, chordHoldMs);
    }
  });

  test('a lane comes back from its song piece for piece', () {
    final g = chordBlocks.firstWhere((item) => item.label == 'G');
    final lane = [
      LaneRest(durationMs: 500),
      LaneChord(g, durationMs: 1500),
      LaneNote(string: 6, fret: 3, durationMs: 500),
      LaneRest(durationMs: 250),
      LaneNote(
        string: 6,
        fret: 5,
        durationMs: 250,
        technique: const Technique(attack: Attack.hammerOn),
      ),
    ];
    final back = laneFromSong(songFromLane(lane, tempoBpm: 60))!;

    expect(back.map(_told), lane.map(_told));
  });

  test(
    'a stack that is not in the book is not a lane, and nor is one on bass',
    () {
      TabSong stack(Instrument instrument) => TabSong(
        title: 'Stack',
        tempoBpm: 60,
        instrument: instrument,
        notes: const [
          TabNote(timeMs: 500, string: 1, fret: 9, durationMs: 500, midi: 73),
          TabNote(timeMs: 500, string: 2, fret: 1, durationMs: 500, midi: 60),
        ],
      );

      expect(laneFromSong(stack(Instrument.guitar)), isNull);
      expect(laneFromSong(stack(Instrument.bass)), isNull);
    },
  );

  test('a line written as riff text is a lane of notes with no rests', () {
    // 100 bpm: a beat is 600 ms, and each note sounds for 85% of it.
    final read = readRiffText('E2:1 G2:1 A2:2', tempoBpm: 100);
    final lane = laneFromSong(
      TabSong(
        title: 'Riff',
        tempoBpm: 100,
        bars: read.bars,
        notes: placeOnNeck(read.pitches, instrument: Instrument.guitar),
      ),
    )!;

    expect(lane.every((piece) => piece is LaneNote), isTrue);
    expect(lane.map((piece) => piece.durationMs).take(2), [600, 600]);
  });

  test('barre and sevenths stay in the book, under their own groups', () {
    expect(
      chordBlocks.where(
        (block) =>
            block.group == ChordGroup.barre && block.label == 'Bm E-shape',
      ),
      hasLength(1),
    );
    expect(
      blocksIn(ChordGroup.seventh, 'm7').map((block) => block.label),
      contains('Em7'),
    );
    expect(
      blocksIn(ChordGroup.seventh, '7').map((block) => block.label),
      contains('F#7'),
    );
    expect(blocksIn(ChordGroup.open, '').map((block) => block.label), [
      'G',
      'C',
      'D',
      'E',
      'Em',
      'A',
      'Am',
      'Dm',
      'Bm',
    ]);
  });
}
