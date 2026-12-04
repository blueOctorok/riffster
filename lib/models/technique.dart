/// How a note is started.
///
/// A hammer-on, pull-off, tap, or slide is stored on the note it
/// arrives at, because that is the note the hand is changing to.
enum Attack { picked, hammerOn, pullOff, tap, legatoSlide, shiftSlide }

/// How far a bend goes, in half-steps. A half bend is one fret's worth
/// of pitch with the string still fretted where it was.
enum BendReach {
  half(1),
  full(2),
  oneAndAHalf(3);

  const BendReach(this.halfSteps);

  /// 1, 2, or 3. The riff text writes these as `b1`, `b2`, and `b3`.
  final int halfSteps;

  static BendReach? byHalfSteps(int halfSteps) {
    for (final reach in values) {
      if (reach.halfSteps == halfSteps) return reach;
    }
    return null;
  }
}

/// What the bend does after it leaves the fretted note.
enum BendShape {
  /// Rises and stays up.
  up,

  /// Rises, then comes back to the fretted pitch.
  release,

  /// The string is already bent when the note is picked.
  preBend,

  /// Already bent, then let back down.
  preBendRelease,
}

/// A bend: how far, and whether it comes back down.
class Bend {
  const Bend({required this.reach, this.shape = BendShape.up});

  final BendReach reach;
  final BendShape shape;

  @override
  bool operator ==(Object other) =>
      other is Bend && other.reach == reach && other.shape == shape;

  @override
  int get hashCode => Object.hash(reach, shape);
}

/// A mark that can sit on a note alongside how it was started.
enum NoteMark {
  vibrato,
  tremoloPicking,
  accent,
  palmMute,

  /// The fretting hand mutes the string. The stage draws an X.
  dead,

  letRing,
  staccato,
  ghost,
  naturalHarmonic,
  pinchHarmonic,
  trill,
}

/// Everything about a note that is not its pitch and its place.
///
/// Left off, a note is picked and held, which is what every song
/// written before techniques was.
class Technique {
  const Technique({
    this.attack = Attack.picked,
    this.bend,
    this.marks = const {},
  });

  final Attack attack;
  final Bend? bend;
  final Set<NoteMark> marks;

  /// True for a note a file from before techniques would have written.
  bool get isPlain => attack == Attack.picked && bend == null && marks.isEmpty;

  /// A hammer-on, pull-off, or slide has to stay on the string of the
  /// note before it. A tap can land on any string.
  bool get staysOnTheString => switch (attack) {
    Attack.hammerOn ||
    Attack.pullOff ||
    Attack.legatoSlide ||
    Attack.shiftSlide => true,
    Attack.picked || Attack.tap => false,
  };

  /// A bend or a vibrato needs a fretting finger. An open string cannot
  /// hold either.
  bool get needsAFret => bend != null || marks.contains(NoteMark.vibrato);

  @override
  bool operator ==(Object other) =>
      other is Technique &&
      other.attack == attack &&
      other.bend == bend &&
      _sameMarks(other.marks, marks);

  @override
  int get hashCode => Object.hash(attack, bend, Object.hashAll(marks));
}

bool _sameMarks(Set<NoteMark> a, Set<NoteMark> b) {
  if (a.length != b.length) return false;
  for (final mark in a) {
    if (!b.contains(mark)) return false;
  }
  return true;
}

/// The short text a song file and a line of riff text share.
///
/// `h` is a hammer-on, `p` a pull-off, `t` a tap, `ls` a legato slide,
/// `ss` a shift slide. `b1`, `b2`, and `b3` are a half, a full, and a
/// step-and-a-half bend. `r` after the number lets it back down, `p`
/// means it was bent before the pick, and `pr` is both. `~` is vibrato.
/// The rest are `tp` tremolo picking, `>` an accent, `pm` a palm mute,
/// `x` a fret-hand mute, then `lr` `st` `gh` `nh` `ph` `tr` for let
/// ring, staccato, ghost, the two harmonics, and a trill.
///
/// Null when the note is plain, so an old file stays six numbers long.
String? techniqueCode(Technique? technique) {
  if (technique == null || technique.isPlain) return null;
  final parts = <String>[
    switch (technique.attack) {
      Attack.picked => '',
      Attack.hammerOn => 'h',
      Attack.pullOff => 'p',
      Attack.tap => 't',
      Attack.legatoSlide => 'ls',
      Attack.shiftSlide => 'ss',
    },
    if (technique.bend case final bend?) _bendCode(bend),
    for (final mark in NoteMark.values)
      if (technique.marks.contains(mark)) _markCode(mark),
  ].where((part) => part.isNotEmpty).toList();
  return parts.join(',');
}

String _bendCode(Bend bend) {
  final tail = switch (bend.shape) {
    BendShape.up => '',
    BendShape.release => 'r',
    BendShape.preBend => 'p',
    BendShape.preBendRelease => 'pr',
  };
  return 'b${bend.reach.halfSteps}$tail';
}

String _markCode(NoteMark mark) {
  return switch (mark) {
    NoteMark.vibrato => '~',
    NoteMark.tremoloPicking => 'tp',
    NoteMark.accent => '>',
    NoteMark.palmMute => 'pm',
    NoteMark.dead => 'x',
    NoteMark.letRing => 'lr',
    NoteMark.staccato => 'st',
    NoteMark.ghost => 'gh',
    NoteMark.naturalHarmonic => 'nh',
    NoteMark.pinchHarmonic => 'ph',
    NoteMark.trill => 'tr',
  };
}

/// Reads what [techniqueCode] wrote. A plain note is null, which is
/// also what an empty string means.
///
/// Throws [FormatException] when a piece is not a mark this app knows.
Technique? techniqueFromCode(String? code) {
  if (code == null || code.isEmpty) return null;
  var attack = Attack.picked;
  Bend? bend;
  final marks = <NoteMark>{};
  for (final read in _pieces(code)) {
    switch (read) {
      case Attack():
        if (attack != Attack.picked) {
          throw FormatException('Two ways to start one note', code);
        }
        attack = read;
      case Bend():
        if (bend != null) throw FormatException('Two bends on one note', code);
        bend = read;
      case NoteMark():
        marks.add(read);
    }
  }
  final technique = Technique(attack: attack, bend: bend, marks: marks);
  return technique.isPlain ? null : technique;
}

/// The marks in [code]. Commas split them. Without commas they sit
/// against each other, the way `b2~` is a full bend with vibrato.
List<Object> _pieces(String code) {
  final found = <Object>[];
  for (final chunk in code.split(',')) {
    if (chunk.isEmpty) throw FormatException('Empty technique mark', code);
    final one = _piece(chunk);
    if (one != null) {
      found.add(one);
      continue;
    }
    var rest = chunk;
    while (rest.isNotEmpty) {
      final next = _leadingPiece(rest);
      if (next == null) throw FormatException('Not a technique', chunk);
      found.add(next.$1);
      rest = rest.substring(next.$2);
    }
  }
  return found;
}

/// The longest mark [text] starts with, and how many letters it used.
(Object, int)? _leadingPiece(String text) {
  for (final token in _tokens) {
    if (text.startsWith(token)) {
      final piece = _piece(token);
      if (piece != null) return (piece, token.length);
    }
  }
  return null;
}

/// Longest first, so `ls` is a slide and not an `l` nobody wrote.
const _tokens = [
  'b1pr',
  'b2pr',
  'b3pr',
  'b1p',
  'b2p',
  'b3p',
  'b1r',
  'b2r',
  'b3r',
  'b1',
  'b2',
  'b3',
  'ls',
  'ss',
  'pm',
  'lr',
  'st',
  'gh',
  'nh',
  'ph',
  'tp',
  'tr',
  'h',
  'p',
  't',
  'x',
  '>',
  '~',
];

/// One piece of a technique code, or null when it is not one.
Object? _piece(String piece) {
  return switch (piece) {
    'h' => Attack.hammerOn,
    'p' => Attack.pullOff,
    't' => Attack.tap,
    'ls' => Attack.legatoSlide,
    'ss' => Attack.shiftSlide,
    '~' => NoteMark.vibrato,
    'tp' => NoteMark.tremoloPicking,
    '>' => NoteMark.accent,
    'pm' => NoteMark.palmMute,
    'x' => NoteMark.dead,
    'lr' => NoteMark.letRing,
    'st' => NoteMark.staccato,
    'gh' => NoteMark.ghost,
    'nh' => NoteMark.naturalHarmonic,
    'ph' => NoteMark.pinchHarmonic,
    'tr' => NoteMark.trill,
    _ => _bend(piece),
  };
}

Bend? _bend(String piece) {
  if (!piece.startsWith('b') || piece.length < 2) return null;
  final reach = BendReach.byHalfSteps(int.tryParse(piece[1]) ?? 0);
  if (reach == null) return null;
  final shape = switch (piece.substring(2)) {
    '' => BendShape.up,
    'r' => BendShape.release,
    'p' => BendShape.preBend,
    'pr' => BendShape.preBendRelease,
    _ => null,
  };
  if (shape == null) return null;
  return Bend(reach: reach, shape: shape);
}
