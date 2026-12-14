import 'chord_lane.dart';

/// A bar the band sits out, the way a chart writes it.
const _sitsOut = '-';

final _cardName = RegExp(r'^([A-G][#b]?)(.*)$');

/// The qualities the band can play as they are named.
const _bandQualities = {'', 'm', '5', '7', 'm7', 'maj7'};

/// What the band plays under a chord card called [name].
///
/// The band knows six kinds of chord. A sus or an add9 has no third to
/// get wrong, so root and fifth sit under it cleanly. A diminished or
/// an augmented chord has a fifth the band would clash with, so the
/// band leaves that bar alone.
String bandChordFor(String name) {
  final match = _cardName.firstMatch(name);
  if (match == null) return _sitsOut;
  final quality = match.group(2)!;
  if (_bandQualities.contains(quality)) return name;
  if (quality.startsWith('sus') || quality.startsWith('add')) {
    return '${match.group(1)}5';
  }
  return _sitsOut;
}

/// The chord chart the band reads, written from the chord cards in
/// [lane]. Empty when the lane has no chord card.
///
/// The chart is read off beat by beat: each beat names the chord card
/// that is ringing when it lands. Single notes and rests after a chord
/// are played over it, so the chord carries on under them. A bar with
/// one chord is written once, and a bar with a change is written a
/// beat at a time, which is how the band splits a bar.
String chartFromLane(
  List<LanePiece> lane, {
  required int tempoBpm,
  required int beatsPerBar,
}) {
  if (!lane.any((piece) => piece is LaneChord)) return '';
  final steps = laneSteps(lane, tempoBpm: tempoBpm);
  final beats = (steps.last / laneStepsPerBeat).ceil();
  final bars = <String>[];
  String? ringing;
  var piece = 0;
  for (var bar = 0; bar * beatsPerBar < beats; bar++) {
    final names = <String?>[];
    for (var beat = 0; beat < beatsPerBar; beat++) {
      final step = (bar * beatsPerBar + beat) * laneStepsPerBeat;
      // Every card that has started by this beat. The last one is the
      // one still ringing.
      for (; piece < lane.length && steps[piece] <= step; piece++) {
        final placed = lane[piece];
        if (placed is LaneChord) ringing = bandChordFor(placed.block.grip.name);
      }
      names.add(ringing);
    }
    bars.add(_barText(names));
  }
  return bars.join(' | ');
}

/// One bar of the chart from the chord on each of its beats. Null is a
/// beat before the first chord card.
String _barText(List<String?> names) {
  final first = names.nonNulls.firstOrNull;
  if (first == null || names.contains(_sitsOut)) return _sitsOut;
  // A bar that opens with single notes is played over the chord it is
  // heading for, so every beat has a name and the bar splits evenly.
  final filled = [for (final name in names) name ?? first];
  return filled.toSet().length == 1 ? first : filled.join(' ');
}
