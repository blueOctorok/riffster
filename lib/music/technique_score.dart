import 'dart:math' as math;

import '../models/technique.dart';
import 'song_timeline.dart';

/// How close a bend has to get to the pitch it was aiming at.
///
/// A third of a fret. First guess: a bend is rarely parked on the
/// exact cent, and this has not been measured on a recording yet.
const bendCloseSemitones = 0.35;

/// How wide a wobble has to be before it counts as vibrato.
///
/// A fifth of a semitone. First guess, wider than a tuner needle's
/// twitch and narrower than a half bend.
const vibratoSpanSemitones = 0.2;

/// How many picks inside one written note count as tremolo picking.
///
/// First guess. The pick that starts the note is one of them.
const tremoloPicks = 4;

/// One line on the end card: "Bends 6 of 8".
class TechniqueTally {
  TechniqueTally(this.label);

  final String label;
  var asked = 0;
  var heard = 0;
}

/// The techniques a run can confirm from the guitar signal.
///
/// A tick here never changes Hit, Early, Late, or Miss. A note that
/// was played right and whose technique was not heard is still a hit.
class TechniqueLedger {
  final bends = TechniqueTally('Bends');
  final hammers = TechniqueTally('Hammer-ons');
  final pulls = TechniqueTally('Pull-offs');
  final slides = TechniqueTally('Slides');
  final vibrato = TechniqueTally('Vibrato');
  final tremolo = TechniqueTally('Tremolo');

  final _open = <_Watch>[];

  List<TechniqueTally> get lines => [
    for (final tally in [bends, hammers, pulls, slides, vibrato, tremolo])
      if (tally.asked > 0) tally,
  ];

  void reset() {
    for (final tally in [bends, hammers, pulls, slides, vibrato, tremolo]) {
      tally.asked = 0;
      tally.heard = 0;
    }
    _open.clear();
  }

  /// The note was played. [picked] is false when the new pitch arrived
  /// with no pick attack, which is what a hammer, a pull, and a legato
  /// slide sound like.
  void noteLanded(SongMoment moment, {required bool picked}) {
    final technique = _technique(moment);
    if (technique == null) return;
    switch (technique.attack) {
      case Attack.hammerOn:
        _count(hammers, heard: !picked);
      case Attack.pullOff:
        _count(pulls, heard: !picked);
      case Attack.legatoSlide:
        _count(slides, heard: !picked);
      case Attack.picked || Attack.tap || Attack.shiftSlide:
        break;
    }
    final bend = technique.bend;
    if (bend != null) {
      bends.asked++;
      final rise = switch (bend.reach) {
        BendReach.half => 1.0,
        BendReach.full => 2.0,
        BendReach.oneAndAHalf => 3.0,
      };
      _open.add(_Watch(moment, bends, target: moment.notes.first.midi + rise));
    }
    if (technique.marks.contains(NoteMark.vibrato)) {
      vibrato.asked++;
      _open.add(_Watch(moment, vibrato));
    }
    if (technique.marks.contains(NoteMark.tremoloPicking)) {
      tremolo.asked++;
      _open.add(_Watch(moment, tremolo, picks: picked ? 1 : 0));
    }
  }

  /// A sound inside a bend, a vibrato, or a tremolo. True when it
  /// belongs to that technique, so it is not an extra wrong note.
  bool swallow(double atMs, {required bool picked}) {
    var swallowed = false;
    for (final watch in _open) {
      if (atMs < watch.startMs || atMs > watch.endMs) continue;
      // The pick that starts the note is the note itself.
      if (atMs - watch.startMs < 50 && picked) continue;
      if (watch.tally == tremolo && picked) watch.picks++;
      swallowed = true;
    }
    return swallowed;
  }

  /// The pitch that is ringing now, as a MIDI number that can fall
  /// between notes. 67.4 is a little sharp of G4.
  void hearPitch(double atMs, double midi) {
    for (final watch in _open) {
      if (atMs < watch.startMs || atMs > watch.endMs || watch.passed) continue;
      watch.low = math.min(watch.low ?? midi, midi);
      watch.high = math.max(watch.high ?? midi, midi);
      if (watch.tally == bends &&
          watch.high! >= watch.target! - bendCloseSemitones) {
        watch.passed = true;
      }
      if (watch.tally == vibrato &&
          watch.high! - watch.low! >= vibratoSpanSemitones) {
        watch.passed = true;
      }
    }
  }

  /// Closes techniques whose note has finished ringing.
  void tick(double positionMs) {
    for (final watch in _open) {
      if (watch.closed || positionMs < watch.endMs) continue;
      watch.closed = true;
      if (watch.tally == tremolo && watch.picks >= tremoloPicks) {
        watch.passed = true;
      }
      if (watch.passed) watch.tally.heard++;
    }
    _open.removeWhere((watch) => watch.closed);
  }

  void _count(TechniqueTally tally, {required bool heard}) {
    tally.asked++;
    if (heard) tally.heard++;
  }
}

Technique? _technique(SongMoment moment) {
  if (moment.notes.length != 1) return null;
  return moment.notes.single.technique;
}

class _Watch {
  _Watch(this.moment, this.tally, {this.target, this.picks = 0});

  final SongMoment moment;
  final TechniqueTally tally;
  final double? target;
  var picks = 0;
  double? low;
  double? high;
  var passed = false;
  var closed = false;

  int get startMs => moment.timeMs;
  int get endMs => moment.timeMs + moment.notes.first.durationMs;
}
