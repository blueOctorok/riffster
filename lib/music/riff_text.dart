import 'dart:collection';
import 'dart:math' as math;

import '../audio/pitch.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import 'place_on_neck.dart';

/// A line of music written as text, the way the app's own riffs are.
///
/// Each note is a name, a colon, and how many beats it lasts:
///
///     E1:1 G1:.5 A1:.5@h | Bb1:2 -:1 C2:1/3 D3:1@b2~
///
/// `E1` is the open low E of a bass, and octaves change at C, so the
/// note above B1 is C2. `-` is a rest. A length can be a fraction, for
/// triplets. `@` then a technique code, the same codes a song file
/// stores, so `A1:.5@h` is a hammer-on and `D3:1@b2~` is a full bend
/// with vibrato. `|` ends a bar, and every bar has to hold exactly
/// [beatsPerBar] beats. A bar that does not add up is a typing mistake,
/// and it is caught here instead of being heard as a riff that drifts.
///
/// Returns the pitches for [placeOnNeck], and the bars.
({List<Pitch> pitches, List<SongBar> bars}) readRiffText(
  String text, {
  required int tempoBpm,
  int beatsPerBar = 4,
}) {
  final beatMs = 60000 / tempoBpm;
  final pitches = <Pitch>[];
  final bars = <SongBar>[];
  // Where the next note starts, in beats from the top.
  var beat = 0.0;

  for (final barText in text.split('|')) {
    final tokens = barText.trim().split(RegExp(r'\s+'));
    if (tokens.first.isEmpty) continue;
    final barStart = beat;
    for (final token in tokens) {
      final (name, beats, technique) = _nameAndBeats(token);
      if (name != '-') {
        final lengthMs = beats * beatMs;
        pitches.add((
          timeMs: (beat * beatMs).round(),
          // A little air before the next note, so two of the same pitch
          // in a row are two notes to the eye.
          durationMs: (lengthMs * 0.85).round(),
          midi: _midiOf(name),
          technique: technique,
        ));
      }
      beat += beats;
    }
    // Three thirds do not add up to exactly one in binary, so "equal"
    // has to mean "closer than anyone could type".
    final held = beat - barStart;
    if ((held - beatsPerBar).abs() > 0.001) {
      throw FormatException(
        'Bar ${bars.length + 1} holds $held beats, not $beatsPerBar',
        barText,
      );
    }
    // Snapped to the whole beat, so that rounding never piles up.
    beat = barStart + beatsPerBar;
    bars.add(
      SongBar(
        startMs: (barStart * beatMs).round(),
        endMs: (beat * beatMs).round(),
        beats: beatsPerBar,
      ),
    );
  }
  return (pitches: pitches, bars: bars);
}

/// How finely a written line is cut. 24 steps to a beat holds a
/// sixteenth, a triplet, and a thirty-second exactly, so none of them
/// has to be rounded to the other's grid.
const _stepsPerBeat = 24;

/// A sixteenth. A note cut short is written no shorter than this.
const _shortestSteps = _stepsPerBeat ~/ 4;

/// [song] as riff text: [readRiffText] run backwards.
///
/// Riff text is one note at a time, so a chord is written as its top
/// note, the one the ear follows. A note lasts until the next one
/// starts. It is cut short, with a rest after it, only when it sounds
/// for well under that. [fromBar] and [toBar] count from zero and
/// include both ends. A song with no bar lines is an empty string.
String writeRiffText(TabSong song, {int fromBar = 0, int? toBar}) {
  final bars = song.bars;
  final lastBar = toBar ?? bars.length - 1;
  // For each bar, the note that starts on each step. A tree map hands
  // the steps back in order.
  final lines = [
    for (var bar = 0; bar < bars.length; bar++) SplayTreeMap<int, TabNote>(),
  ];
  for (final note in song.notes) {
    var bar = bars.lastIndexWhere((bar) => bar.startMs <= note.timeMs);
    if (bar < 0) continue;
    var step = (_stepsIn(bars[bar]) * _shareOf(bars[bar], note.timeMs)).round();
    // A note a hair before the bar line belongs to the bar after it.
    if (step >= _stepsIn(bars[bar])) {
      bar++;
      step = 0;
    }
    if (bar >= bars.length) continue;
    final top = lines[bar][step];
    if (top == null || note.midi > top.midi) lines[bar][step] = note;
  }
  return [
    for (var bar = fromBar; bar <= lastBar && bar < bars.length; bar++)
      _barText(bars[bar], lines[bar]),
  ].join(' | ');
}

int _stepsIn(SongBar bar) => bar.beats * _stepsPerBeat;

/// How far through [bar] a time is, from 0 to 1. A file can change
/// tempo, so a bar is measured against its own length.
double _shareOf(SongBar bar, int timeMs) {
  return (timeMs - bar.startMs) / (bar.endMs - bar.startMs);
}

String _barText(SongBar bar, SplayTreeMap<int, TabNote> line) {
  final total = _stepsIn(bar);
  final stepMs = (bar.endMs - bar.startMs) / total;
  final starts = line.keys.toList();
  final tokens = <String>[];
  var at = 0;
  for (var i = 0; i < starts.length; i++) {
    final note = line[starts[i]]!;
    if (starts[i] > at) tokens.add('-:${_beatsText(starts[i] - at)}');
    final gap = (i + 1 < starts.length ? starts[i + 1] : total) - starts[i];
    final length = _writtenSteps(note.durationMs / stepMs, gap);
    final code = techniqueCode(note.technique);
    tokens.add(
      '${pitchName(note.midi)}:${_beatsText(length)}'
      '${code == null ? '' : '@$code'}',
    );
    at = starts[i] + length;
  }
  if (at < total) tokens.add('-:${_beatsText(total - at)}');
  return tokens.join(' ');
}

/// How long a note is written, in steps. [sounded] is how long it
/// rings and [gap] is how long until the next note.
///
/// The reader gives every note 85% of its length, so anything near
/// that fills the gap. Below 60% the silence is on purpose, and the
/// note is written to the sixteenth above what it sounds for. A rest
/// too short to be a sixteenth is not worth writing.
int _writtenSteps(double sounded, int gap) {
  if (sounded >= gap * 0.6) return gap;
  final cut = math.max(
    _shortestSteps,
    (sounded / _shortestSteps).ceil() * _shortestSteps,
  );
  return gap - cut >= _shortestSteps ? cut : gap;
}

/// Steps as beats: `2`, `1/2`, `3/4`. A fraction has no rounding, so
/// three thirds still add up to a beat when they are read back.
String _beatsText(int steps) {
  final shared = steps.gcd(_stepsPerBeat);
  final over = _stepsPerBeat ~/ shared;
  return over == 1 ? '${steps ~/ shared}' : '${steps ~/ shared}/$over';
}

(String name, double beats, Technique? technique) _nameAndBeats(String token) {
  final parts = token.split(':');
  if (parts.length != 2) {
    throw FormatException('A note is a name, a colon, and beats', token);
  }
  final marked = parts[1].split('@');
  if (marked.length > 2) {
    throw FormatException('A note has one @ for its technique', token);
  }
  final fraction = marked[0].split('/');
  final beats = fraction.length == 2
      ? double.parse(fraction[0]) / double.parse(fraction[1])
      : double.parse(marked[0]);
  final technique = marked.length == 2 ? techniqueFromCode(marked[1]) : null;
  return (parts[0], beats, technique);
}

const _semitonesAboveC = {
  'C': 0,
  'D': 2,
  'E': 4,
  'F': 5,
  'G': 7,
  'A': 9,
  'B': 11,
};

final _noteName = RegExp(r'^([A-G])([#b]?)(\d)$');

/// The MIDI number of a name like `E1`, `F#2`, or `Bb1`.
int _midiOf(String name) {
  final match = _noteName.firstMatch(name);
  if (match == null) throw FormatException('Not a note name', name);
  final accidental = switch (match[2]) {
    '#' => 1,
    'b' => -1,
    _ => 0,
  };
  // MIDI counts C-1 as 0, so octave 1 starts at 24.
  final octave = int.parse(match[3]!);
  return 12 * (octave + 1) + _semitonesAboveC[match[1]]! + accidental;
}
