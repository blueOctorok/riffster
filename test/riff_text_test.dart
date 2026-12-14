import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/models/technique.dart';
import 'package:riffster/music/place_on_neck.dart';
import 'package:riffster/music/riff_text.dart';

/// What was read, as a song. The writer never looks at string or fret,
/// so every note sits on string 1.
TabSong _songOf(
  ({List<Pitch> pitches, List<SongBar> bars}) read, {
  required int tempoBpm,
}) {
  return TabSong(
    title: 'Read',
    tempoBpm: tempoBpm,
    bars: read.bars,
    notes: [
      for (final pitch in read.pitches)
        TabNote(
          timeMs: pitch.timeMs,
          string: 1,
          fret: 0,
          durationMs: pitch.durationMs,
          midi: pitch.midi,
          technique: pitch.technique,
        ),
    ],
  );
}

void main() {
  test('a name and a length become a pitch at a time', () {
    // 100 bpm, so a beat is 600 ms.
    final read = readRiffText('E1:1 G1:.5 A1:.5 Bb1:2', tempoBpm: 100);

    expect(read.pitches.map((pitch) => pitch.midi), [28, 31, 33, 34]);
    expect(read.pitches.map((pitch) => pitch.timeMs), [0, 600, 900, 1200]);
    // A note sounds for most of its length, with a little air after.
    expect(read.pitches.first.durationMs, 510);
  });

  test('octaves change at C, and sharps and flats move a semitone', () {
    final read = readRiffText('B1:1 C2:1 C#2:1 Db2:1', tempoBpm: 100);

    expect(read.pitches.map((pitch) => pitch.midi), [35, 36, 37, 37]);
  });

  test('a rest takes its time and makes no note', () {
    final read = readRiffText('-:1 E1:1 -:1.5 E1:.5', tempoBpm: 100);

    expect(read.pitches.map((pitch) => pitch.timeMs), [600, 2100]);
  });

  test('a length can be a fraction, and three thirds are one beat', () {
    final read = readRiffText(
      'A1:2/3 A1:1/3 A1:1/3 A1:1/3 A1:1/3 A1:2 | A1:4',
      tempoBpm: 100,
    );

    expect(read.pitches.map((pitch) => pitch.timeMs), [
      0,
      400,
      600,
      800,
      1000,
      1200,
      2400,
    ]);
  });

  test('every bar line gives a bar of the right length', () {
    final four = readRiffText('E1:4 | E1:2 E1:2 |', tempoBpm: 120);
    expect(four.bars.map((bar) => (bar.startMs, bar.endMs, bar.beats)), [
      (0, 2000, 4),
      (2000, 4000, 4),
    ]);

    final three = readRiffText('E1:3 | E1:3', tempoBpm: 120, beatsPerBar: 3);
    expect(three.bars.map((bar) => (bar.startMs, bar.endMs, bar.beats)), [
      (0, 1500, 3),
      (1500, 3000, 3),
    ]);
  });

  test('a bar that does not add up is a mistake, and says which bar', () {
    expect(
      () => readRiffText('E1:4 | E1:1 E1:1 E1:1', tempoBpm: 100),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('Bar 2 holds 3.0 beats'),
        ),
      ),
    );
  });

  test('a mark after the beats is the note\'s technique', () {
    final read = readRiffText(
      'E1:2 F1:2@h | G1:1@b2~ A1:1@p B1:2',
      tempoBpm: 100,
    );

    expect(read.pitches[0].technique, isNull);
    expect(read.pitches[1].technique!.attack, Attack.hammerOn);
    expect(read.pitches[2].technique!.bend!.reach, BendReach.full);
    expect(read.pitches[2].technique!.marks, {NoteMark.vibrato});
    expect(read.pitches[3].technique!.attack, Attack.pullOff);
    expect(read.pitches[4].technique, isNull);
    expect(
      () => readRiffText('E1:4@nope', tempoBpm: 100),
      throwsFormatException,
    );
  });

  test('a song written as text reads back as the same line', () {
    const text =
        'E1:1 G1:.5 A1:.5@h Bb1:2 | -:1 E1:1 -:1.5 E1:.5 | '
        'A1:2/3 A1:1/3 A1:1/3 A1:1/3 A1:1/3 A1:2@b2~ | D2:4';
    final first = readRiffText(text, tempoBpm: 100);
    final written = writeRiffText(_songOf(first, tempoBpm: 100));
    final second = readRiffText(written, tempoBpm: 100);

    expect(second.pitches, first.pitches);
    expect(second.bars.map((bar) => (bar.startMs, bar.endMs)), [
      for (final bar in first.bars) (bar.startMs, bar.endMs),
    ]);
    // A rest is still a rest, and a fraction is still a fraction.
    expect(written, contains('-:3/2'));
    expect(written, contains('A1:2/3'));
  });

  test('a chord is written as its top note, and bars can be picked', () {
    final song = TabSong(
      title: 'Stack',
      tempoBpm: 120,
      bars: const [
        SongBar(startMs: 0, endMs: 2000),
        SongBar(startMs: 2000, endMs: 4000),
      ],
      notes: const [
        TabNote(timeMs: 0, string: 6, fret: 3, durationMs: 2000, midi: 43),
        TabNote(timeMs: 0, string: 1, fret: 3, durationMs: 2000, midi: 67),
        TabNote(timeMs: 2000, string: 5, fret: 0, durationMs: 1000, midi: 45),
      ],
    );

    // The A stops halfway through its bar, so the rest is written.
    expect(writeRiffText(song), 'G4:4 | A2:2 -:2');
    expect(writeRiffText(song, fromBar: 1), 'A2:2 -:2');
    expect(writeRiffText(song, toBar: 0), 'G4:4');
    // No bar lines, nothing to write a bar from.
    expect(
      writeRiffText(TabSong(title: '', tempoBpm: 120, notes: song.notes)),
      '',
    );
  });

  test('anything that is not a note is a mistake', () {
    expect(() => readRiffText('H1:4', tempoBpm: 100), throwsFormatException);
    expect(() => readRiffText('E1', tempoBpm: 100), throwsFormatException);
  });
}
