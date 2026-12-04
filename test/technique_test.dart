import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/song_file.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/models/technique.dart';

void main() {
  test('a technique code comes back as the technique it was', () {
    const written = Technique(
      attack: Attack.hammerOn,
      bend: Bend(reach: BendReach.full, shape: BendShape.release),
      marks: {NoteMark.vibrato, NoteMark.palmMute},
    );

    expect(techniqueFromCode(techniqueCode(written)), written);
    expect(techniqueFromCode('b2~')!.bend!.reach, BendReach.full);
    expect(techniqueFromCode('b2~')!.marks, {NoteMark.vibrato});
    expect(techniqueCode(null), isNull);
    expect(() => techniqueFromCode('nope'), throwsFormatException);
  });

  test('a plain note stays six numbers, and a technique is the seventh', () {
    final plain = TabSong(
      title: 'Plain',
      tempoBpm: 80,
      instrument: Instrument.guitar,
      notes: const [
        TabNote(timeMs: 0, string: 1, fret: 0, durationMs: 400, midi: 64),
      ],
    );
    final bent = TabSong(
      title: 'Bent',
      tempoBpm: 80,
      instrument: Instrument.guitar,
      notes: const [
        TabNote(
          timeMs: 0,
          string: 1,
          fret: 3,
          durationMs: 400,
          midi: 67,
          technique: Technique(bend: Bend(reach: BendReach.half)),
        ),
      ],
    );

    final plainRow = (songToJson(plain)['notes'] as List).single as List;
    expect(plainRow, hasLength(6));
    expect(songFromJson(songToJson(plain))!.notes.single.technique, isNull);

    final bentRow = (songToJson(bent)['notes'] as List).single as List;
    expect(bentRow, hasLength(7));
    final again = songFromJson(songToJson(bent))!.notes.single;
    expect(again.technique!.bend!.reach, BendReach.half);

    // A file from before techniques has no seventh entry.
    expect(songFromJson(songToJson(plain))!.notes.single.fret, 0);
  });
}
