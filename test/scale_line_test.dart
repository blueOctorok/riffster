import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/music/scale_line.dart';

void main() {
  test('a scale climbs every string to the 12th fret and comes back', () {
    final song = practiceLine(
      instrument: Instrument.guitar,
      kind: LineKind.minorPentatonic,
    );

    expect(song.title, 'A minor pentatonic');
    expect(song.notes.first.midi, song.notes.last.midi);

    final strings = {for (final note in song.notes) note.string};
    expect(strings, {1, 2, 3, 4, 5, 6});
    expect(song.notes.map((note) => note.fret), contains(0));
    expect(song.notes.map((note) => note.fret), contains(neckTopFret));

    // The first position is two notes on every string, not one string
    // played all the way up.
    final firstPosition = song.notes.take(12).map((note) => note.string);
    expect(firstPosition, [6, 6, 5, 5, 4, 4, 3, 3, 2, 2, 1, 1]);

    // The way down is the way up, reversed, and the top note is the turn.
    final halfway = song.notes.length ~/ 2;
    final up = song.notes.take(halfway + 1).map((note) => note.midi);
    final down = song.notes.skip(halfway).map((note) => note.midi);
    expect(down, up.toList().reversed);

    // One pass of the neck is a sitting, not a few seconds.
    expect(song.lengthMs, greaterThan(40000));
  });

  test('every note belongs to that scale, and each scale is its own', () {
    final seen = <LineKind, Set<int>>{};
    for (final instrument in Instrument.values) {
      for (final kind in LineKind.values) {
        final song = practiceLine(instrument: instrument, kind: kind);
        final allowed = {
          for (final step in kind.steps) (kind.root + step) % 12,
        };
        expect(song.title, kind.titleFor(kind.root));
        for (final note in song.notes) {
          expect(note.midi % 12, isIn(allowed), reason: song.title);
          expect(
            note.fret,
            inInclusiveRange(0, neckTopFret),
            reason: song.title,
          );
          expect(
            instrument.openStringMidi[note.string - 1] + note.fret,
            note.midi,
            reason: song.title,
          );
        }
        seen[kind] = {for (final note in song.notes) note.midi % 12};
      }
    }

    // G major pentatonic and A minor pentatonic are not the same frets.
    expect(
      seen[LineKind.majorPentatonic],
      isNot(seen[LineKind.minorPentatonic]),
    );
  });
}
