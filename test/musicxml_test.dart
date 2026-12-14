import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/import/imported_score.dart';
import 'package:riffster/import/part_choices.dart';
import 'package:riffster/models/instrument.dart';

/// One note of a part with no tab staff, the way the file reader sends
/// it: a pitch and a time, on string 0.
Map<String, Object?> _note(int timeMs, int midi) {
  return {
    'timeMs': timeMs,
    'durationMs': 600,
    'string': 0,
    'fret': 0,
    'midi': midi,
  };
}

Map<String, Object?> _part(String name, List<Map<String, Object?>> notes) {
  return {'name': name, 'tuning': <int>[], 'notes': notes};
}

/// What `tool/check_reader.cjs` sees the reader send for
/// `test/fixtures/musicxml_notation.musicxml`, plus a part too wide
/// for any neck.
ImportedScore _notationFile() {
  return ImportedScore.fromJson({
    'title': 'Notation check',
    'tempoBpm': 100,
    'tracks': [
      _part('Tune', [
        _note(0, 52),
        _note(600, 55),
        _note(1200, 60),
        _note(1200, 64),
        _note(1800, 66),
        _note(2400, 69),
      ]),
      _part('Low', [_note(0, 28), _note(1200, 33), _note(2400, 38)]),
      _part('Keys', [_note(0, 30), _note(600, 90)]),
    ],
  });
}

Map<String, (PartUse, String)> _choices(
  Instrument playing,
  ImportedScore score,
) {
  return {
    for (final choice in partChoicesFor(playing, score.tracks))
      choice.track.name: (choice.use, choice.detail),
  };
}

void main() {
  test('on guitar, a part with no tab is played where it was written', () {
    final score = _notationFile().withNotationOnTheNeck();

    expect(_choices(Instrument.guitar, score), {
      'Tune': (PartUse.written, '5 notes · placed on the neck'),
      'Low': (PartUse.unavailable, 'A bass part · switch to Bass to play it'),
      'Keys': (PartUse.unavailable, 'Not a guitar part'),
    });

    final song = score.toSong(score.tracks.first, fallbackTitle: 'File');
    expect(song.instrument, Instrument.guitar);
    // The chord on the third beat is its top note, and no pitch moved.
    expect(song.notes.map((note) => note.midi), [52, 55, 64, 66, 69]);
    final open = Instrument.guitar.openStringMidi;
    for (final note in song.notes) {
      expect(open[note.string - 1] + note.fret, note.midi);
    }
  });

  test('on bass, the low part is the bass part, and the tune is a melody', () {
    final score = _notationFile().withNotationOnTheNeck();

    expect(_choices(Instrument.bass, score), {
      'Tune': (PartUse.melody, '5 notes'),
      'Low': (PartUse.written, '3 notes · placed on the neck'),
      'Keys': (PartUse.melody, '2 notes'),
    });

    final song = score.toSong(score.tracks[1], fallbackTitle: 'File');
    expect(song.instrument, Instrument.bass);
    expect(song.notes.map((note) => note.midi), [28, 33, 38]);
    final open = Instrument.bass.openStringMidi;
    for (final note in song.notes) {
      expect(open[note.string - 1] + note.fret, note.midi);
    }
  });

  test('a Guitar Pro part with no strings is still not a guitar part', () {
    // The same numbers, without the MusicXML step.
    expect(_choices(Instrument.guitar, _notationFile()), {
      'Tune': (PartUse.unavailable, 'Not a guitar part'),
      'Low': (PartUse.unavailable, 'Not a guitar part'),
      'Keys': (PartUse.unavailable, 'Not a guitar part'),
    });
  });
}
