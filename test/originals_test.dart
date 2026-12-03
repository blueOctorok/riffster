import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/library_item.dart';
import 'package:riffster/data/originals.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/music/place_on_neck.dart';

void main() {
  test('the app comes with riffs, melodies, and old tunes', () {
    int count(SongSource source, Instrument instrument) {
      return builtInSongs
          .where(
            (item) =>
                item.source == source && item.song.instrument == instrument,
          )
          .length;
    }

    // A dozen riffs and three melodies, on each instrument.
    for (final instrument in Instrument.values) {
      expect(count(SongSource.original, instrument), 15);
      expect(count(SongSource.oldTune, instrument), 3);
    }
    expect(
      builtInSongs.where((item) => item.source == SongSource.yours),
      isEmpty,
    );
  });

  test('no two songs share a name', () {
    final ids = [for (final item in builtInSongs) item.id];

    expect(ids.toSet(), hasLength(ids.length));
  });

  test('every song is whole bars of notes on its own neck', () {
    for (final item in builtInSongs) {
      final song = item.song;
      final reason = '${song.title} ${song.instrument.name}';
      expect(song.notes, isNotEmpty, reason: reason);
      expect(item.about, isNotEmpty, reason: reason);
      // The last note ends inside the last bar, so nothing spills.
      expect(song.lengthMs, lessThanOrEqualTo(song.bars.last.endMs));
      expect(song.lengthMs, greaterThan(song.bars.last.startMs));
      final open = song.instrument.openStringMidi;
      for (final note in song.notes) {
        expect(note.fret, inInclusiveRange(0, topPlacedFret), reason: reason);
        expect(open[note.string - 1] + note.fret, note.midi, reason: reason);
      }
    }
  });

  test('the guitar line is the bass line, one octave higher', () {
    final bass = builtInSongs.where(
      (item) => item.song.instrument == Instrument.bass,
    );
    for (final item in bass) {
      final guitar = builtInSongs.firstWhere(
        (other) =>
            other.song.title == item.song.title &&
            other.song.instrument == Instrument.guitar,
      );
      final bassPitches = [
        for (final note in item.song.notes) (note.timeMs, note.midi),
      ];
      final guitarPitches = [
        for (final note in guitar.song.notes) (note.timeMs, note.midi - 12),
      ];
      expect(guitarPitches, bassPitches, reason: item.song.title);
    }
  });

  test('a riff stays where a beginner can reach it', () {
    // The melodies go up the neck on purpose. Everything else should
    // sit in the first seven frets. The guitar copy is placed again,
    // so this check stays on the bass line it was written for.
    const melodies = {'Open Window', 'Paper Boats', 'Last Train Out'};
    for (final item in builtInSongs) {
      if (item.song.instrument != Instrument.bass) continue;
      if (melodies.contains(item.song.title)) continue;
      final highest = item.song.notes
          .map((note) => note.fret)
          .reduce((a, b) => a > b ? a : b);
      expect(highest, lessThanOrEqualTo(7), reason: item.song.title);
    }
  });
}
