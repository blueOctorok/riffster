import 'package:flutter/foundation.dart';

import '../audio/pitch.dart';
import '../models/instrument.dart';
import 'place_on_neck.dart';

/// One sitting of Find the note.
///
/// The app names a note. Anywhere, any octave of that name counts, on
/// any string. This octave wants that exact pitch. A sound with no
/// pitch is ignored, so a scratch does not fail the note.
class FindNote extends ChangeNotifier {
  FindNote({required Instrument instrument, int seed = 1}) {
    // Assigned in the body so the call stays `instrument:` and `seed:`.
    // An initializing formal would publish the private field names.
    _instrument = instrument;
    _seed = seed;
    _asked = _draw(avoidRepeat: false);
  }

  late Instrument _instrument;
  var _exact = false;
  late int _seed;
  late int _asked;
  var _found = 0;
  int? _heard;
  var _gotIt = false;

  Instrument get instrument => _instrument;

  /// True when the octave is part of the answer.
  bool get exact => _exact;

  /// A pitch class (0 to 11, C is 0) until [exact], then a MIDI number.
  int get asked => _asked;

  /// How many named notes have been played correctly this sitting.
  int get found => _found;

  /// The last wrong pitch, if the last try missed.
  int? get heard => _heard;

  /// True when the last try was the note that was asked for.
  bool get gotIt => _gotIt;

  void setInstrument(Instrument instrument) {
    if (instrument == _instrument) return;
    _instrument = instrument;
    _fresh();
  }

  void setExact(bool exact) {
    if (exact == _exact) return;
    _exact = exact;
    _fresh();
  }

  /// [midi] is what was played. Null is a sound the detector could not
  /// name, and it leaves the question where it is.
  void play(int? midi) {
    if (midi == null) return;
    if (_matches(midi)) {
      _found++;
      _heard = null;
      _gotIt = true;
      _asked = _draw(avoidRepeat: true);
    } else {
      _heard = midi;
      _gotIt = false;
    }
    notifyListeners();
  }

  void _fresh() {
    _heard = null;
    _gotIt = false;
    _asked = _draw(avoidRepeat: true);
    notifyListeners();
  }

  bool _matches(int midi) {
    if (_exact) return midi == _asked;
    return midi % 12 == _asked % 12;
  }

  /// The next question. The same seed always walks the same list, so a
  /// test can know what comes next. The player just hears a new note.
  int _draw({required bool avoidRepeat}) {
    final roll = _next();
    if (!_exact) {
      final note = roll % 12;
      if (avoidRepeat && note == _asked % 12) return (note + 1) % 12;
      return note;
    }
    final range = placedRange(_instrument);
    final span = range.highest - range.lowest + 1;
    final note = range.lowest + roll % span;
    if (avoidRepeat && note == _asked) {
      return range.lowest + (note - range.lowest + 1) % span;
    }
    return note;
  }

  int _next() {
    _seed = (_seed * 1664525 + 1013904223) & 0x7fffffff;
    return _seed;
  }
}

/// The name on the screen. Anywhere is "F#". This octave is "F#2",
/// spelled the same way the Heard box spells a played note.
String findNoteName(int asked, {required bool exact}) {
  final spelled = pitchName(exact ? asked : asked + 12);
  if (exact) return spelled;
  return spelled.replaceAll(RegExp(r'-?\d+$'), '');
}
