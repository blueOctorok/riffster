import '../models/technique.dart';
import 'chord_lane.dart';

/// A technique chip on a selected lane note.
enum LaneChip {
  hammer(label: 'Hammer'),
  pull(label: 'Pull'),
  slide(label: 'Slide'),
  bend(label: 'Bend'),
  vibrato(label: 'Vibrato'),
  tremolo(label: 'Tremolo'),
  tap(label: 'Tap'),
  palm(label: 'Palm'),
  dead(label: 'Mute'),
  accent(label: 'Accent');

  const LaneChip({required this.label});

  final String label;
}

/// What [chip] writes onto the note. The bend chip is a full bend.
/// Half and one-and-a-half stay in the lessons, where the level picks them.
Technique techniqueOfChip(LaneChip chip) {
  return switch (chip) {
    LaneChip.hammer => const Technique(attack: Attack.hammerOn),
    LaneChip.pull => const Technique(attack: Attack.pullOff),
    LaneChip.slide => const Technique(attack: Attack.legatoSlide),
    LaneChip.bend => const Technique(bend: Bend(reach: BendReach.full)),
    LaneChip.vibrato => const Technique(marks: {NoteMark.vibrato}),
    LaneChip.tremolo => const Technique(marks: {NoteMark.tremoloPicking}),
    LaneChip.tap => const Technique(attack: Attack.tap),
    LaneChip.palm => const Technique(marks: {NoteMark.palmMute}),
    LaneChip.dead => const Technique(marks: {NoteMark.dead}),
    LaneChip.accent => const Technique(marks: {NoteMark.accent}),
  };
}

/// The chips that make sense for the note at [index].
///
/// Empty when that spot is a chord or a rest. A hammer-on needs a
/// lower note on the same string just before it. A bend needs a fret.
Set<LaneChip> chipsForLane(List<LanePiece> lane, int index) {
  if (index < 0 || index >= lane.length) return const {};
  final piece = lane[index];
  if (piece is! LaneNote) return const {};
  final offers = {
    LaneChip.tremolo,
    LaneChip.tap,
    LaneChip.palm,
    LaneChip.dead,
    LaneChip.accent,
  };
  if (piece.fret > 0) {
    offers
      ..add(LaneChip.bend)
      ..add(LaneChip.vibrato);
  }
  final earlier = _noteBefore(lane, index);
  if (earlier != null && earlier.string == piece.string) {
    if (piece.fret > earlier.fret) offers.add(LaneChip.hammer);
    if (piece.fret < earlier.fret) offers.add(LaneChip.pull);
    if (piece.fret != earlier.fret) offers.add(LaneChip.slide);
  }
  return offers;
}

/// The last single note before [index], skipping rests. A chord ends
/// the line, because a hammer-on does not come out of a chord.
LaneNote? _noteBefore(List<LanePiece> lane, int index) {
  for (var at = index - 1; at >= 0; at--) {
    final piece = lane[at];
    if (piece is LaneNote) return piece;
    if (piece is LaneRest) continue;
    return null;
  }
  return null;
}
