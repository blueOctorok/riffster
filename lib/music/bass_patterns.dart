import '../models/instrument.dart';
import 'chord_lane.dart';
import 'place_on_neck.dart';

/// A one-bar bass line that fits any chord: the shapes a bass player
/// reaches for first.
///
/// [steps] is semitones above the root, in the order played, with
/// [perBeat] notes to a beat. A pattern shorter than its bar starts
/// over, and a bar of three beats takes the first three beats of it.
/// [minorSteps] is the same line under a minor chord, when the third
/// or the seventh in it has to move.
enum BassPattern {
  rootNotes(label: 'Root notes', perBeat: 1, steps: [0]),
  rootAndFifth(label: 'Root and fifth', perBeat: 1, steps: [0, 7]),
  rootAndOctave(label: 'Root and octave', perBeat: 2, steps: [0, 12]),
  arpeggio(
    label: 'Arpeggio',
    perBeat: 1,
    steps: [0, 4, 7, 12],
    minorSteps: [0, 3, 7, 12],
  ),
  walkUp(
    label: 'Walk up',
    perBeat: 1,
    steps: [0, 2, 4, 5],
    minorSteps: [0, 2, 3, 5],
  ),
  pentatonicBox(
    label: 'Pentatonic box',
    perBeat: 2,
    steps: [0, 2, 4, 7, 9, 12, 9, 7],
    minorSteps: [0, 3, 5, 7, 10, 12, 10, 7],
  );

  const BassPattern({
    required this.label,
    required this.perBeat,
    required this.steps,
    this.minorSteps,
  });

  final String label;
  final int perBeat;
  final List<int> steps;
  final List<int>? minorSteps;
}

/// One bar of [pattern] on [pitchClass] (C is 0), as single notes for
/// the lane.
///
/// The root is the lowest one a four-string bass has, so the line has
/// the whole neck above it. Where each note sits is left to
/// [placeOnNeck], which keeps the hand in one place.
List<LaneNote> bassPatternBar(
  BassPattern pattern, {
  required int pitchClass,
  required bool minor,
  required int tempoBpm,
  required int beatsPerBar,
}) {
  final lowest = Instrument.bass.openStringMidi.last;
  final root = lowest + (pitchClass - lowest) % 12;
  final steps = minor ? pattern.minorSteps ?? pattern.steps : pattern.steps;
  final noteMs = (60000 / tempoBpm / pattern.perBeat).round();
  final placed = placeOnNeck([
    for (var i = 0; i < beatsPerBar * pattern.perBeat; i++)
      (
        timeMs: i * noteMs,
        durationMs: noteMs,
        midi: root + steps[i % steps.length],
        technique: null,
      ),
  ], instrument: Instrument.bass);
  return [
    for (final note in placed)
      LaneNote(string: note.string, fret: note.fret, durationMs: noteMs),
  ];
}
