import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/originals.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/models/technique.dart';
import 'package:riffster/music/place_on_neck.dart';
import 'package:riffster/music/song_level.dart';

void main() {
  test('Iron Horse is palm muted, and Easy takes the mutes off', () {
    final hard = _song('Iron Horse');
    expect(
      hard.notes.every(
        (note) => note.technique?.marks.contains(NoteMark.palmMute) ?? false,
      ),
      isTrue,
    );
    final easy = songAtLevel(hard, SongLevel.easy);
    expect(easy.notes.every((note) => note.technique == null), isTrue);
    final medium = songAtLevel(hard, SongLevel.medium);
    expect(
      medium.notes.every(
        (note) => note.technique?.marks.contains(NoteMark.palmMute) ?? false,
      ),
      isTrue,
    );
  });

  test('a bend becomes the note it was going to', () {
    final hard = _song('Lamplight');
    final bent = hard.notes.where((note) => note.technique?.bend != null);
    expect(bent, isNotEmpty);
    final easy = songAtLevel(hard, SongLevel.easy);
    for (var i = 0; i < hard.notes.length; i++) {
      final from = hard.notes[i];
      final bend = from.technique?.bend;
      if (bend == null) {
        expect(easy.notes[i].midi, from.midi);
        continue;
      }
      expect(easy.notes[i].technique, isNull);
      expect(easy.notes[i].midi, from.midi + bend.reach.halfSteps);
      expect(easy.notes[i].fret, from.fret + bend.reach.halfSteps);
    }
  });

  test('funk slides when two notes share a string', () {
    final notes = [
      _note(string: 6, fret: 0, midi: 40),
      _note(string: 6, fret: 3, midi: 43),
    ];
    final marked = techniquesForFeel(notes, BandFeel.funk, melody: false);
    expect(marked[1].technique?.attack, Attack.legatoSlide);
    expect(marked[0].technique, isNull);
  });

  test('every shipped song stays on the neck at every level', () {
    for (final item in builtInSongs) {
      for (final level in SongLevel.values) {
        final song = songAtLevel(item.song, level);
        final reason = '${song.title} ${song.instrument.name} ${level.name}';
        final open = song.instrument.openStringMidi;
        for (final note in song.notes) {
          expect(note.fret, inInclusiveRange(0, topPlacedFret), reason: reason);
          expect(open[note.string - 1] + note.fret, note.midi, reason: reason);
          final technique = note.technique;
          if (technique != null && technique.needsAFret) {
            expect(note.fret, greaterThan(0), reason: reason);
          }
          if (level == SongLevel.easy) {
            expect(technique, isNull, reason: reason);
          }
        }
      }
    }
  });
}

TabSong _song(String title) {
  return builtInSongs
      .firstWhere(
        (item) =>
            item.song.title == title &&
            item.song.instrument == Instrument.guitar,
      )
      .song;
}

TabNote _note({required int string, required int fret, required int midi}) {
  return TabNote(
    timeMs: fret * 100,
    string: string,
    fret: fret,
    durationMs: 200,
    midi: midi,
  );
}
