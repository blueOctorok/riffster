import '../models/instrument.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import '../music/position_fingering.dart';

/// How long one dash of a text tab lasts.
///
/// A text tab does not say. Most are typed so that a bar is as wide as
/// its notes need, which is why fitting each bar to four beats is the
/// first guess. A tab typed on a strict grid reads better as a fixed
/// sixteenth or eighth a dash.
enum DashWorth {
  fitBars(label: 'Fit each bar'),
  sixteenth(label: '1/16 a dash'),
  eighth(label: '1/8 a dash');

  const DashWorth({required this.label});

  final String label;
}

/// A tab typed as text, as a song for [playing].
///
/// A tab is one line of dashes per string, top string first, with fret
/// numbers where the notes are:
///
/// ```text
/// G|-------2-----|
/// D|---2-5---5---|
/// A|-3-----------|
/// E|-------------|
/// ```
///
/// Six lines is a guitar and four is a bass. Lines of lyrics and chord
/// names between them are skipped. The pitches are exact. The rhythm
/// is a guess, because a text tab has none: see [DashWorth].
///
/// `h p / \ t` before a fret say how it is reached, and `b ~` after it
/// say what happens to it. `x` is a muted string. A mark this app does
/// not know is dropped and the note is kept.
///
/// Throws a [FormatException] whose message can be shown as it is.
/// Nothing comes back half read.
TabSong readTextTab(
  String text, {
  required String title,
  required int tempoBpm,
  required Instrument playing,
  DashWorth dash = DashWorth.fitBars,
}) {
  final systems = _systemsIn(text);
  if (systems.isEmpty) {
    throw const FormatException(
      'No tab lines found. A tab has one line of dashes for each string.',
    );
  }
  final instrument = _instrumentOf(systems);
  if (instrument != playing) {
    throw FormatException(
      'A ${instrument.label.toLowerCase()} tab · '
      'switch to ${instrument.label} to play it',
    );
  }

  final beatMs = 60000 / tempoBpm;
  final barMs = beatMs * 4;
  // With a fixed length for each dash, this many dashes fill a bar.
  final stepsPerBar = dash == DashWorth.eighth ? 8 : 16;
  final stepMs = barMs / stepsPerBar;
  final notes = <TabNote>[];
  // Whole bars before the system being read. Every system starts on a
  // bar line.
  var barsBefore = 0;
  for (final system in systems) {
    final open = _openStrings(system, instrument);
    final bars = dash == DashWorth.fitBars ? _barsOf(system) : const <_Span>[];
    final startMs = barsBefore * barMs;
    double timeOf(int column) {
      if (bars.isEmpty) return startMs + _stepsBefore(system, column) * stepMs;
      final found = bars.lastIndexWhere((bar) => bar.start <= column);
      final bar = found < 0 ? 0 : found;
      // The place across the bar's width is the place in its four
      // beats, to the nearest sixteenth.
      final across = (column - bars[bar].start) / bars[bar].width;
      return startMs + (bar + (across * 16).round().clamp(0, 15) / 16) * barMs;
    }

    for (var line = 0; line < system.length; line++) {
      // A string plays one note at a time, so two frets that land on
      // one sixteenth are a sixteenth apart.
      var earliestMs = 0.0;
      for (final fret in _fretsOn(system[line].body)) {
        final timeMs = timeOf(fret.column) < earliestMs
            ? earliestMs
            : timeOf(fret.column);
        earliestMs = timeMs + beatMs / 4;
        final midi = open[line] + fret.fret;
        if (midi < instrument.lowestMidi) {
          throw FormatException(
            'That tab is tuned lower than a '
            '${instrument.label.toLowerCase()} here can go.',
          );
        }
        notes.add(
          TabNote(
            timeMs: timeMs.round(),
            string: line + 1,
            fret: fret.fret,
            durationMs: 0,
            midi: midi,
            technique: fret.technique,
          ),
        );
      }
    }
    final steps = _stepsBefore(system, system.first.body.length);
    barsBefore += bars.isEmpty ? (steps / stepsPerBar).ceil() : bars.length;
  }
  if (notes.isEmpty) {
    throw const FormatException('That tab has lines but no fret numbers.');
  }

  notes.sort((a, b) => a.timeMs.compareTo(b.timeMs));
  return TabSong(
    title: title,
    tempoBpm: tempoBpm,
    instrument: instrument,
    notes: assignPositionFingers(
      _withLengths(
        notes,
        endMs: (barsBefore * barMs).round(),
        longestMs: barMs.round(),
      ),
      instrument: instrument,
    ),
    bars: [
      for (var bar = 0; bar < barsBefore; bar++)
        SongBar(
          startMs: (bar * barMs).round(),
          endMs: ((bar + 1) * barMs).round(),
        ),
    ],
  );
}

/// One line of a tab: the string's name, when it has one, and the
/// dashes and frets after it.
typedef _Line = ({String? label, String body});

/// The columns of one bar: from [start] up to but not including the
/// bar line after it.
typedef _Span = ({int start, int width});

/// A fret number on a line, the column it starts in, and how the tab
/// says it is played.
typedef _Fret = ({int column, int fret, Technique? technique});

/// A string name, a bar line or colon, then dashes, frets, and marks.
final _tabLine = RegExp(
  r'^\s*([A-Ga-g][#b]?)?\s*[|:]?([-\d|hpbrxtsvHPBRXTSV/\\~^()<>=.:*\[\] ]+)$',
);

/// The groups of tab lines in [text]. Lines that sit one under another
/// are one system, the way a line of music is.
List<List<_Line>> _systemsIn(String text) {
  final systems = <List<_Line>>[];
  var system = <_Line>[];
  for (final raw in [...text.split('\n'), '']) {
    final line = _lineFrom(raw.trimRight());
    if (line != null) {
      system.add(line);
    } else if (system.isNotEmpty) {
      systems.add(system);
      system = [];
    }
  }
  return systems;
}

/// [raw] as a tab line, or null for lyrics, chord names, and anything
/// else that is not strings and frets.
_Line? _lineFrom(String raw) {
  final match = _tabLine.firstMatch(raw);
  if (match == null) return null;
  final body = match.group(2)!.trimRight();
  // "x4" over a repeat and "Bb" over a bar are not strings. A string
  // is mostly dashes.
  if ('-'.allMatches(body).length < 3) return null;
  return (label: match.group(1), body: body);
}

/// Six lines is a guitar and four is a bass, and a tab is one or the
/// other all the way through.
Instrument _instrumentOf(List<List<_Line>> systems) {
  Instrument? found;
  for (final system in systems) {
    final instrument = switch (system.length) {
      6 => Instrument.guitar,
      4 => Instrument.bass,
      final count => throw FormatException(
        'A group of $count tab lines. A guitar tab has six lines and a '
        'bass tab has four.',
      ),
    };
    if (found != null && found != instrument) {
      throw const FormatException(
        'That tab has both four-line and six-line groups.',
      );
    }
    found = instrument;
  }
  return found!;
}

const _letters = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};

/// The open pitch of each line of [system], top line first.
///
/// A line with no name, or its usual name, is the usual string. A line
/// named something else is that string tuned to the nearest note of
/// that name, which is what "D" on the lowest line means: drop D.
List<int> _openStrings(List<_Line> system, Instrument instrument) {
  final standard = instrument.openStringMidi;
  return [
    for (var line = 0; line < system.length; line++)
      switch (system[line].label) {
        null => standard[line],
        final label => () {
          final shift = switch (label.substring(1)) {
            '#' => 1,
            'b' => -1,
            _ => 0,
          };
          final wanted = _letters[label[0].toUpperCase()]! + shift;
          // The distance to the nearest note of that name, from six
          // semitones down to five up.
          final move = (wanted - standard[line] + 6) % 12 - 6;
          return standard[line] + move;
        }(),
      },
  ];
}

/// The bars of [system], from the bar lines on its top line. Empty
/// when it has none.
///
/// Most tabs put one dash after each bar line before the first note,
/// for room. When every bar on every line opens with a dash, that
/// column is padding and is left out of the bar's width. Without this
/// a note on beat one would read as a sixteenth late.
List<_Span> _barsOf(List<_Line> system) {
  final top = system.first.body;
  if (!top.contains('|')) return const [];
  final spans = <_Span>[];
  var start = 0;
  for (var column = 0; column <= top.length; column++) {
    if (column < top.length && top[column] != '|') continue;
    if (column > start) spans.add((start: start, width: column - start));
    start = column + 1;
  }
  final padded = spans.every(
    (span) =>
        span.width > 1 &&
        system.every(
          (line) =>
              span.start >= line.body.length || line.body[span.start] == '-',
        ),
  );
  if (!padded) return spans;
  return [
    for (final span in spans) (start: span.start + 1, width: span.width - 1),
  ];
}

/// How many columns of [system] come before [column], not counting
/// bar lines. With a fixed length for each dash, a bar line takes no
/// time.
int _stepsBefore(List<_Line> system, int column) {
  final top = system.first.body;
  var steps = 0;
  for (var at = 0; at < column; at++) {
    if (at >= top.length || top[at] != '|') steps++;
  }
  return steps;
}

/// The frets on one line, left to right, with their techniques.
List<_Fret> _fretsOn(String body) {
  final frets = <_Fret>[];
  // How the next fret is reached, when a mark came before it.
  Attack? arriving;
  var column = 0;
  while (column < body.length) {
    final char = body[column].toLowerCase();
    final start = column;
    column++;
    if (char == 'x') {
      // A muted string has no fret. It is written on the open string.
      frets.add((
        column: start,
        fret: 0,
        technique: const Technique(marks: {NoteMark.dead}),
      ));
      arriving = null;
      continue;
    }
    if (!_isDigit(char)) {
      arriving = switch (char) {
        'h' => Attack.hammerOn,
        'p' => Attack.pullOff,
        '/' || r'\' || 's' => Attack.legatoSlide,
        't' => Attack.tap,
        // A dash ends whatever was being reached for.
        '-' || '|' => null,
        _ => arriving,
      };
      continue;
    }
    var fret = int.parse(char);
    // "12" is the twelfth fret. "55" is the fifth fret twice, because
    // no neck has a fifty-fifth.
    if (column < body.length && _isDigit(body[column])) {
      final two = fret * 10 + int.parse(body[column]);
      if (two <= 24) {
        fret = two;
        column++;
      }
    }

    // What follows the fret: a bend, with the fret it reaches, and a
    // vibrato.
    Bend? bend;
    var vibrato = false;
    while (column < body.length) {
      final mark = body[column].toLowerCase();
      if (mark == 'b') {
        column++;
        final target = _numberAt(body, column);
        column += target?.length ?? 0;
        final reach = target == null
            ? null
            : BendReach.byHalfSteps(int.parse(target) - fret);
        var shape = BendShape.up;
        // "7b9r7" lets the bend back down to where it started.
        if (column < body.length && body[column].toLowerCase() == 'r') {
          shape = BendShape.release;
          column++;
          column += _numberAt(body, column)?.length ?? 0;
        }
        bend = Bend(reach: reach ?? BendReach.full, shape: shape);
      } else if (mark == '~' || mark == 'v') {
        vibrato = true;
        column++;
      } else {
        break;
      }
    }

    frets.add((
      column: start,
      fret: fret,
      technique: _techniqueFor(
        fret: fret,
        before: frets.lastOrNull?.fret,
        arriving: arriving,
        bend: bend,
        vibrato: vibrato,
      ),
    ));
    arriving = null;
  }
  return frets;
}

/// The technique of one fret, with anything the hand cannot do taken
/// out. The note itself is always kept.
Technique? _techniqueFor({
  required int fret,
  required int? before,
  required Attack? arriving,
  required Bend? bend,
  required bool vibrato,
}) {
  var attack = arriving ?? Attack.picked;
  if (attack != Attack.picked && attack != Attack.tap) {
    // A hammer, a pull, and a slide all come from another fret on this
    // string. With nothing before it, or the same fret, there is no
    // such move.
    if (before == null || before == fret) {
      attack = Attack.picked;
    } else if (attack != Attack.legatoSlide) {
      // Which of the two it is depends on the direction, whatever
      // letter was typed.
      attack = fret > before ? Attack.hammerOn : Attack.pullOff;
    }
  }
  // An open string has no finger on it to bend or shake.
  final fretted = fret > 0;
  final technique = Technique(
    attack: attack,
    bend: fretted ? bend : null,
    marks: {if (vibrato && fretted) NoteMark.vibrato},
  );
  return technique.isPlain ? null : technique;
}

bool _isDigit(String char) =>
    char.compareTo('0') >= 0 && char.compareTo('9') <= 0;

/// The digits at [column] of [body], or null when there are none.
String? _numberAt(String body, int column) {
  var end = column;
  while (end < body.length && _isDigit(body[end])) {
    end++;
  }
  return end == column ? null : body.substring(column, end);
}

/// [notes] with lengths. A text tab does not say how long a note
/// lasts, so each one rings until the next note starts, and no longer
/// than [longestMs].
List<TabNote> _withLengths(
  List<TabNote> notes, {
  required int endMs,
  required int longestMs,
}) {
  final starts = {for (final note in notes) note.timeMs}.toList()..sort();
  final nextStart = {
    for (var i = 0; i < starts.length; i++)
      starts[i]: i + 1 < starts.length ? starts[i + 1] : endMs,
  };
  return [
    for (final note in notes)
      TabNote(
        timeMs: note.timeMs,
        string: note.string,
        fret: note.fret,
        durationMs: (nextStart[note.timeMs]! - note.timeMs).clamp(1, longestMs),
        midi: note.midi,
        technique: note.technique,
      ),
  ];
}
