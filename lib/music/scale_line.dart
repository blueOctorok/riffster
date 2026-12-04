import '../models/band_chart.dart';
import '../models/instrument.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import 'position_fingering.dart';

/// C is 0. The names match the ones a player says out loud.
const pitchNames = [
  'C',
  'C#',
  'D',
  'Eb',
  'E',
  'F',
  'F#',
  'G',
  'Ab',
  'A',
  'Bb',
  'B',
];

/// A scale or an arpeggio, as semitones above its root.
///
/// The list stops before the octave. [practiceLine] adds the octave,
/// then walks back down, so the top note is played once.
enum LineKind {
  major(
    label: 'Major',
    scale: true,
    steps: [0, 2, 4, 5, 7, 9, 11],
    chord: '',
    root: 7,
  ),
  minor(
    label: 'Minor',
    scale: true,
    steps: [0, 2, 3, 5, 7, 8, 10],
    chord: 'm',
    root: 9,
  ),
  majorPentatonic(
    label: 'Maj pent',
    scale: true,
    steps: [0, 2, 4, 7, 9],
    chord: '',
    root: 7,
  ),
  minorPentatonic(
    label: 'Min pent',
    scale: true,
    steps: [0, 3, 5, 7, 10],
    chord: 'm',
    root: 9,
  ),
  blues(
    label: 'Blues',
    scale: true,
    steps: [0, 3, 5, 6, 7, 10],
    chord: '7',
    root: 9,
  ),
  majorArpeggio(
    label: 'Major',
    scale: false,
    steps: [0, 4, 7],
    chord: '',
    root: 7,
  ),
  minorArpeggio(
    label: 'Minor',
    scale: false,
    steps: [0, 3, 7],
    chord: 'm',
    root: 9,
  ),
  dominant7(
    label: '7',
    scale: false,
    steps: [0, 4, 7, 10],
    chord: '7',
    root: 9,
  ),
  major7(
    label: 'Maj7',
    scale: false,
    steps: [0, 4, 7, 11],
    chord: 'maj7',
    root: 7,
  ),
  minor7(label: 'm7', scale: false, steps: [0, 3, 7, 10], chord: 'm7', root: 9);

  const LineKind({
    required this.label,
    required this.scale,
    required this.steps,
    required this.chord,
    required this.root,
  });

  /// The word on the chip.
  final String label;

  /// True for a scale, false for an arpeggio. The two rows of chips
  /// are this.
  final bool scale;

  /// Semitones above the root, not including the octave.
  final List<int> steps;

  /// The one key this exercise is in, as a pitch class. C is 0.
  ///
  /// A scale here is the whole neck, so there is one of each and not
  /// one for every root. Major shapes are in G and minor shapes are in
  /// A, the two keys a guitarist meets first. G major pentatonic and A
  /// minor pentatonic are different notes, so the frets change with the chip.
  final int root;

  /// The chord the band holds under this line, as the letters that
  /// follow the root: nothing for major, `m`, `7`. A blues scale sits
  /// over a 7 chord, which is the sound of a blues.
  final String chord;

  static final scales = [
    for (final kind in values)
      if (kind.scale) kind,
  ];
  static final arpeggios = [
    for (final kind in values)
      if (!kind.scale) kind,
  ];

  /// "E major", "A minor pentatonic", "G7".
  String titleFor(int pitchClass) {
    final root = pitchNames[pitchClass];
    return switch (this) {
      major => '$root major',
      minor => '$root minor',
      majorPentatonic => '$root major pentatonic',
      minorPentatonic => '$root minor pentatonic',
      blues => '$root blues',
      majorArpeggio => '$root major arpeggio',
      minorArpeggio => '$root minor arpeggio',
      dominant7 => '${root}7',
      major7 => '$root maj7',
      minor7 => '${root}m7',
    };
  }
}

/// How far up the neck a scale exercise climbs.
///
/// The 12th fret is an octave above the open string, and every guitar
/// has one. Past it, the same patterns start over an octave higher.
const neckTopFret = 12;

/// [kind] played across the neck: a few notes on each string, then the
/// hand moves up and does that again, from the nut to the [neckTopFret],
/// and then the same trip back down.
///
/// Two notes a string for a pentatonic or an arpeggio, three for a
/// seven-note scale. That is one position. The next position starts
/// just above where this one ended, so the notes join up instead of
/// starting over.
///
/// Quarter notes at [tempoBpm]. The frets are written out here. The
/// placer looks for the smallest hand move, and moving up to the next
/// position is the point of the exercise, the same reason a finger
/// warm-up names its own frets.
TabSong practiceLine({
  required Instrument instrument,
  required LineKind kind,
  int tempoBpm = 80,
}) {
  final tones = {for (final step in kind.steps) (kind.root + step) % 12};
  final open = instrument.openStringMidi;
  // Seven notes fill three a string. Fewer than that fills two.
  final perString = kind.steps.length >= 7 ? 3 : 2;
  // The last fret already played on each string. The next position
  // starts above it. -1 lets the nut count as not-yet-played.
  final playedTo = List.filled(open.length, -1);
  final climb = <({int string, int fret, int midi})>[];
  while (true) {
    final position = <({int string, int fret, int midi})>[];
    // Low string first, so a position climbs the staff.
    for (var index = open.length - 1; index >= 0; index--) {
      final string = index + 1;
      final notes = <({int string, int fret, int midi})>[];
      for (var fret = playedTo[index] + 1; fret <= neckTopFret; fret++) {
        final midi = open[index] + fret;
        if (!tones.contains(midi % 12)) continue;
        notes.add((string: string, fret: fret, midi: midi));
        if (notes.length == perString) break;
      }
      if (notes.isEmpty) continue;
      playedTo[index] = notes.last.fret;
      position.addAll(notes);
    }
    if (position.isEmpty) break;
    climb.addAll(position);
  }
  // Back down the way we came. The top note is the turn, so it is not
  // played twice.
  final route = [...climb, ...climb.reversed.skip(1)];
  final beatMs = 60000 / tempoBpm;
  return TabSong(
    title: kind.titleFor(kind.root),
    tempoBpm: tempoBpm,
    instrument: instrument,
    // One chord all the way through, on the line's own root.
    band: BandChart(
      feel: BandFeel.rock,
      chords: '${pitchNames[kind.root]}${kind.chord}',
    ),
    notes: assignPositionFingers([
      for (var i = 0; i < route.length; i++)
        TabNote(
          timeMs: (i * beatMs).round(),
          string: route[i].string,
          fret: route[i].fret,
          durationMs: (beatMs * 0.85).round(),
          midi: route[i].midi,
        ),
    ], instrument: instrument),
  ).withCommonTimeBars();
}

/// How many frets above the lowest open string [pitchClass] sits.
///
/// Zero means the root is that open string. An E on a bass is 0. A C
/// is 8, because there is no C below the low E.
int rootFret(Instrument instrument, int pitchClass) {
  final lowest = instrument.openStringMidi.last % 12;
  return (pitchClass - lowest + 12) % 12;
}

/// The lowest note of [pitchClass] the neck can play.
///
/// Pitch classes wrap every 12 semitones, and C is 0. The lowest open
/// string is some class already. The distance forward to the root is
/// how many frets above that open string the scale has to start. An E
/// scale on a bass starts on the open E. A C scale starts eight
/// frets higher, because there is no C below that E.
int lowestRoot(Instrument instrument, int pitchClass) {
  return instrument.openStringMidi.last + rootFret(instrument, pitchClass);
}
