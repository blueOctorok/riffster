import '../models/tab_song.dart';
import 'chord_book.dart';

/// Original chord practice. Every grip is the one the importer uses, so
/// a finger learned here is the finger a song will show. The last step is
/// a short change we wrote. No copyrighted song is included.
final chordCourse = <TabSong>[
  _course('Em', [openEm]),
  _course('E', [openE]),
  _course('Am', [openAm]),
  _course('C', [openC]),
  _course('G', [openG]),
  _course('D', [openD]),
  _course('A', [openA]),
  _course('Dm', [openDm]),
  _course('Em7', [openEm7]),
  _course('F#7', [fSharp7]),
  _course('Bm', [openBm]),
  _course('Bm barre', [barreBm]),
  _course('G · D · Em · C', [openG, openD, openEm, openC]),
];

const _tempoBpm = 60;

/// At 60 a beat is a second, so a bar of four is this long.
const _barMs = 4 * 60000 ~/ _tempoBpm;

/// [grips] one after another, each held for [chordHoldMs], which is
/// two beats here.
///
/// The bars start at the first strum and not at zero. The half second
/// before it is room for the chord to scroll in, and counting it as
/// music would put every strum half a beat late. A single grip gets a
/// whole bar: two beats ringing, two to lift the hand and set it again.
TabSong _course(String title, List<ChordGrip> grips) {
  final lengthMs = grips.length * chordHoldMs;
  return TabSong(
    title: title,
    tempoBpm: _tempoBpm,
    notes: [
      for (final (index, grip) in grips.indexed)
        ...notesForGrip(grip, chordLeadMs + index * chordHoldMs, chordHoldMs),
    ],
    bars: [
      for (var bar = 0; bar * _barMs < lengthMs; bar++)
        SongBar(
          startMs: chordLeadMs + bar * _barMs,
          endMs: chordLeadMs + (bar + 1) * _barMs,
        ),
    ],
  );
}
