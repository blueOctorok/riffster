import '../models/band_chart.dart';
import '../models/instrument.dart';
import '../models/tab_song.dart';

/// Who is in the band. Rhythm and lead are both guitars: one strums the
/// chords, the other answers with a short run at the end of a phrase.
enum BandVoice { kick, snare, hat, bass, rhythm, lead }

/// One note a band member plays.
class BandNote {
  const BandNote({
    required this.timeMs,
    required this.voice,
    required this.strength,
    this.midi = 0,
    this.durationMs,
  });

  /// Song time, like the notes on the stage.
  final double timeMs;
  final BandVoice voice;

  /// How hard it is played, from 0 to 1. How loud each instrument sits
  /// in the mix is the player's business, not the music's.
  final double strength;

  /// The pitch. A drum has none and leaves this at 0.
  final int midi;

  /// How long it is held. Null for a drum, which just rings.
  final double? durationMs;
}

/// The band behind [song], for a player sitting in [seat].
///
/// The band never plays the part in the player's hands. On guitar that
/// leaves drums, bass, and the other guitar. On bass it leaves drums and
/// both guitars. A song with no chart gets no band.
List<BandNote> bandFor(TabSong song, {required BandSeat seat}) {
  final chart = song.band;
  if (chart == null || song.bars.isEmpty) return const [];
  final bars = _chartBars(chart.chords);
  final groove = _grooves[chart.feel]!;
  final onGuitar = song.instrument == Instrument.guitar;
  final notes = <BandNote>[];

  // Bars the band plays in: all of them, and so far. A pickup bar is
  // not one.
  var playedInAll = 0;
  for (var i = 0; i < song.bars.length; i++) {
    if (bars[i % bars.length].isNotEmpty) playedInAll++;
  }
  var played = 0;

  for (var i = 0; i < song.bars.length; i++) {
    final chords = bars[i % bars.length];
    if (chords.isEmpty) continue;
    final bar = song.bars[i];
    final steps = bar.beats * groove.stepsPerBeat;
    final stepMs = (bar.endMs - bar.startMs) / steps;
    _Chord chordAt(int step) => chords[step * chords.length ~/ steps];
    double timeOf(int step) => bar.startMs + step * stepMs;

    for (var step = 0; step < steps; step++) {
      for (final (voice, pattern) in [
        (BandVoice.kick, groove.kick),
        (BandVoice.snare, groove.snare),
        (BandVoice.hat, groove.hat),
      ]) {
        final strength = _drumStrength[pattern[step % pattern.length]];
        if (strength == null) continue;
        notes.add(
          BandNote(timeMs: timeOf(step), voice: voice, strength: strength),
        );
      }
    }

    // The bass and the rhythm guitar read their rows the same way. A
    // row says when to start a note. How long it lasts is how far the
    // row goes on saying "hold".
    void part(String pattern, {required bool bass}) {
      var holding = false;
      for (var step = 0; step < steps; step++) {
        final chord = chordAt(step);
        var symbol = pattern[step % pattern.length];
        final chordChanged = step > 0 && !identical(chord, chordAt(step - 1));
        // A held note must not hang over into the next chord, so the
        // new chord is struck where the row only said "hold".
        if (symbol == '-' && holding && chordChanged) symbol = bass ? '1' : 'd';
        if (symbol == '.') holding = false;
        if (symbol == '-' || symbol == '.') continue;
        holding = true;
        var end = step + 1;
        while (end < steps &&
            pattern[end % pattern.length] == '-' &&
            identical(chordAt(end), chord)) {
          end++;
        }
        final heldMs = (end - step) * stepMs;
        if (bass) {
          notes.add(
            BandNote(
              timeMs: timeOf(step),
              voice: BandVoice.bass,
              midi: chord.bassNote(symbol),
              strength: step == 0 ? 1 : 0.85,
              durationMs: heldMs * 0.95,
            ),
          );
        } else {
          notes.addAll(
            _strum(chord, timeOf(step), heldMs, strong: symbol == 'D'),
          );
        }
      }
    }

    if (onGuitar && !chart.bassPlaysTheLine) part(groove.bass, bass: true);
    if (!onGuitar || seat == BandSeat.lead) part(groove.strum, bass: false);

    // The lead answers at the end of every fourth bar. A riff shorter
    // than that gets its answer in its last bar.
    final phraseEnd = playedInAll < 4
        ? played == playedInAll - 1
        : played % 4 == 3;
    final playsLead = !onGuitar || seat == BandSeat.rhythm;
    if (playsLead && phraseEnd) {
      notes.addAll(
        _fill(
          chords.last,
          barEndMs: bar.endMs.toDouble(),
          beatMs: stepMs * groove.stepsPerBeat,
          swung: groove.stepsPerBeat == 3,
          shape: _fillShapes[(played ~/ 4) % _fillShapes.length],
        ),
      );
    }
    played++;
  }

  if (onGuitar && chart.bassPlaysTheLine) {
    for (final note in song.notes) {
      notes.add(
        BandNote(
          timeMs: note.timeMs.toDouble(),
          voice: BandVoice.bass,
          midi: _inBassRange(note.midi - 12),
          strength: 0.9,
          durationMs: note.durationMs.toDouble(),
        ),
      );
    }
  }

  return notes..sort((a, b) => a.timeMs.compareTo(b.timeMs));
}

/// What is wrong with a chord chart, in plain words. Null when the
/// band can play it.
///
/// This is the same reader [bandFor] uses, so a chart that passes here
/// cannot fail on the stage.
String? bandChartProblem(String chords) {
  if (chords.trim().isEmpty) return 'Type the chords, a bar at a time.';
  try {
    _chartBars(chords);
    return null;
  } on FormatException catch (error) {
    return '${error.message}: ${error.source}';
  }
}

/// What each drum letter means: how hard the hit is.
const _drumStrength = {'X': 1.0, 'x': 0.75, 'o': 0.45};

/// One feel, written a bar at a time on a grid.
///
/// Every string is one bar cut into equal steps: four to a beat, or
/// three for the feels that swing. Reading across a row is reading the
/// bar from left to right.
///
/// Drums: `X` a hard hit, `x` a hit, `o` a soft one, `-` nothing.
/// Bass: `1` the chord's root, `3` its third, `5` its fifth, `8` the
/// root an octave up, `-` keep holding, `.` stop.
/// Strum: `D` a full strum, `d` a lighter one, `-` let it ring, `.` stop.
class _Groove {
  const _Groove({
    this.stepsPerBeat = 4,
    required this.kick,
    required this.snare,
    required this.hat,
    required this.bass,
    required this.strum,
  });

  final int stepsPerBeat;
  final String kick;
  final String snare;
  final String hat;
  final String bass;
  final String strum;
}

const _grooves = {
  BandFeel.rock: _Groove(
    hat: 'x-x-x-x-x-x-x-x-',
    snare: '----X-------X---',
    kick: 'X-------x-x-----',
    bass: '1-1-1-1-1-1-1-1-',
    strum: 'D-d-D-d-D-d-D-d-',
  ),
  // Each beat is three steps: long, then short.
  BandFeel.shuffle: _Groove(
    stepsPerBeat: 3,
    hat: 'x-xx-xx-xx-x',
    snare: '---X-----X--',
    kick: 'X-----x-----',
    bass: '1-11-11-11-1',
    strum: 'D-dD-dD-dD-d',
  ),
  BandFeel.funk: _Groove(
    hat: 'xoxoxoxoxoxoxoxo',
    snare: '----X--o-o--X---',
    kick: 'X--x------x-----',
    bass: '1--1--..--1-1-..',
    strum: '----D.------D.--',
  ),
  // The "one drop": kick and snare land together on beat three, and
  // beat one is left empty.
  BandFeel.reggae: _Groove(
    hat: 'x-x-x-x-x-x-x-x-',
    snare: '--------X-------',
    kick: '--------X-------',
    bass: '....1-1-5---1-..',
    strum: '--D.--D.--D.--D.',
  ),
  BandFeel.soul: _Groove(
    hat: 'x-x-x-x-x-x-x-x-',
    snare: '----X-------X---',
    kick: 'X-----x-x-------',
    bass: '1-----1-5---5-1-',
    strum: '----D-.-----D-.-',
  ),
  // The hi-hat plays the jazz ride pattern, and the bass walks.
  BandFeel.swing: _Groove(
    stepsPerBeat: 3,
    hat: 'x--X-xx--X-x',
    snare: '------------',
    kick: 'o--o--o--o--',
    bass: '1--3--5--3--',
    strum: 'D-.--D-.----',
  ),
  BandFeel.disco: _Groove(
    hat: 'x-X-x-X-x-X-x-X-',
    snare: '----X-------X---',
    kick: 'X---X---X---X---',
    bass: '1-8-1-8-1-8-1-8-',
    strum: '--D.--D.--D.--D.',
  ),
  BandFeel.gallop: _Groove(
    hat: 'x---x---x---x---',
    snare: '----X-------X---',
    kick: 'X-xxX-xxX-xxX-xx',
    bass: '1-111-111-111-11',
    strum: 'D-ddD-ddD-ddD-dd',
  ),
  // Three, three, two: the kick leans into each bar the way the riff does.
  BandFeel.latin: _Groove(
    hat: 'x-x-x-x-x-x-x-x-',
    snare: '----o-------X---',
    kick: 'X-----x-----x---',
    bass: '1-----5-----1---',
    strum: 'D--d--d-D--d--d-',
  ),
  BandFeel.ballad: _Groove(
    hat: 'x-x-x-x-x-x-x-x-',
    snare: '----X-------X---',
    kick: 'X---------x-----',
    bass: '1-------1---5---',
    strum: 'D-------d-------',
  ),
  BandFeel.punk: _Groove(
    hat: 'X-x-X-x-X-x-X-x-',
    snare: '----X-------X---',
    kick: 'X-x-----X-x-----',
    bass: '1-1-1-1-1-1-1-1-',
    strum: 'D-d-D-d-D-d-D-d-',
  ),
  BandFeel.hipHop: _Groove(
    hat: 'x-x-x-x-x-x-x-x-',
    snare: '----X-------X---',
    kick: 'X------x--x-----',
    bass: '1------1--1-....',
    strum: '----D.------D.--',
  ),
  // Three beats. Bass on one, the chord on two and three.
  BandFeel.waltz: _Groove(
    hat: 'x---x---x---',
    snare: '----o---o---',
    kick: 'X-----------',
    bass: '1-------5---',
    strum: '----d---d---',
  ),
};

/// A chord the band can play: a root, and the notes stacked on it.
class _Chord {
  const _Chord({required this.root, required this.quality});

  /// Which of the twelve notes, counting up from C as 0.
  final int root;
  final _Quality quality;

  /// The bass note for a letter of a bass pattern. Roots sit from the
  /// low E up to the D# above it, the bottom octave of a bass.
  int bassNote(String symbol) {
    final low = 28 + (root - 28) % 12;
    return low +
        switch (symbol) {
          '3' => quality.third,
          '5' => 7,
          '8' => 12,
          _ => 0,
        };
  }

  /// The notes a rhythm guitar strums, low to high. The root sits in
  /// the octave from G2, where barre chords live.
  List<int> get strummed {
    final low = 43 + (root - 43) % 12;
    return [for (final step in quality.strummed) low + step];
  }

  /// The five notes a lead would reach for over this chord, from the
  /// E above middle C, with the octave on top.
  List<int> get leadScale {
    final low = 64 + (root - 64) % 12;
    return [for (final step in quality.leadSteps) low + step, low + 12];
  }
}

/// The kinds of chord a chart can name. [strummed] is semitones above
/// the root: root, fifth, and octave, with the note that gives the chord
/// its colour on top. A power chord has no colour note.
enum _Quality {
  major('', third: 4, strummed: [0, 7, 12, 16]),
  minor('m', third: 3, strummed: [0, 7, 12, 15], minorLead: true),
  five('5', third: 7, strummed: [0, 7, 12], minorLead: true),
  seven('7', third: 4, strummed: [0, 7, 10, 16], minorLead: true),
  minor7('m7', third: 3, strummed: [0, 7, 10, 15], minorLead: true),
  major7('maj7', third: 4, strummed: [0, 7, 11, 16]);

  const _Quality(
    this.suffix, {
    required this.third,
    required this.strummed,
    this.minorLead = false,
  });

  final String suffix;

  /// What a bass plays for "the third". A power chord has none, so its
  /// fifth stands in.
  final int third;
  final List<int> strummed;

  /// True when a lead plays the minor pentatonic over it. That is the
  /// rock and blues sound, and it is what fits a power chord or a 7.
  final bool minorLead;

  List<int> get leadSteps =>
      minorLead ? const [0, 3, 5, 7, 10] : const [0, 2, 4, 7, 9];
}

const _letters = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
final _chordName = RegExp(r'^([A-G])([#b]?)(.*)$');

/// The chart as a list of bars, each a list of chords. A bar the band
/// sits out is an empty list.
///
/// Two bars that name the same chord get the same object, so "did the
/// chord change" is a question about identity.
List<List<_Chord>> _chartBars(String chords) {
  final known = <String, _Chord>{};
  _Chord read(String name) {
    final match = _chordName.firstMatch(name);
    final quality = _Quality.values
        .where((quality) => quality.suffix == match?.group(3))
        .firstOrNull;
    if (match == null || quality == null) {
      throw FormatException('Not a chord the band knows', name);
    }
    final shift = switch (match.group(2)) {
      '#' => 1,
      'b' => -1,
      _ => 0,
    };
    return _Chord(
      root: (_letters[match.group(1)]! + shift) % 12,
      quality: quality,
    );
  }

  return [
    for (final bar in chords.split('|'))
      [
        for (final name in bar.trim().split(RegExp(r'\s+')))
          if (name != '-') known.putIfAbsent(name, () => read(name)),
      ],
  ];
}

/// A strum is not all the strings at once. The pick crosses them, low
/// string first, and the few milliseconds between are what the ear
/// reads as a strum instead of a piano chord.
const _strumSpreadMs = 9.0;

Iterable<BandNote> _strum(
  _Chord chord,
  double timeMs,
  double heldMs, {
  required bool strong,
}) sync* {
  final pitches = chord.strummed;
  for (var i = 0; i < pitches.length; i++) {
    yield BandNote(
      timeMs: timeMs + i * _strumSpreadMs,
      voice: BandVoice.rhythm,
      midi: pitches[i],
      strength: strong ? 1 : 0.6,
      durationMs: heldMs - i * _strumSpreadMs,
    );
  }
}

/// Short runs for the lead, as steps of [_Chord.leadScale]. 0 is the
/// root and 5 is the root an octave up. Each lands on a note of the
/// chord, so it sounds finished.
const _fillShapes = [
  [4, 3, 2, 0],
  [2, 3, 4, 5],
  [3, 2, 1, 0],
];

/// Four notes over the last two beats of a bar.
Iterable<BandNote> _fill(
  _Chord chord, {
  required double barEndMs,
  required double beatMs,
  required bool swung,
  required List<int> shape,
}) sync* {
  final scale = chord.leadScale;
  // Where the off-beat note falls inside a beat: halfway, or two
  // thirds of the way in a feel that swings.
  final offBeat = swung ? 2 / 3 : 1 / 2;
  final starts = [-2.0, -2 + offBeat, -1.0, -1 + offBeat, 0.0];
  for (var i = 0; i < shape.length; i++) {
    yield BandNote(
      timeMs: barEndMs + starts[i] * beatMs,
      voice: BandVoice.lead,
      midi: scale[shape[i]],
      strength: i == shape.length - 1 ? 1 : 0.8,
      durationMs: (starts[i + 1] - starts[i]) * beatMs * 0.95,
    );
  }
}

/// [midi] moved by octaves until a bass can play it: from the open low
/// E up to the E two octaves above.
int _inBassRange(int midi) {
  var note = midi;
  while (note < 28) {
    note += 12;
  }
  while (note > 52) {
    note -= 12;
  }
  return note;
}
