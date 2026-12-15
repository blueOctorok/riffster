import '../audio/pitch.dart';
import '../models/band_chart.dart';
import '../models/instrument.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import 'band.dart';
import 'melody_on_bass.dart';
import 'place_on_neck.dart';
import 'position_fingering.dart';
import 'riff_text.dart';
import 'song_level.dart';
import 'technique_line.dart';

/// What Create asks the AI for.
enum CreateKind {
  lick(label: 'Lick'),
  riff(label: 'Riff'),
  exercise(label: 'Exercise'),
  song(label: 'Song');

  const CreateKind({required this.label});

  final String label;

  /// The lengths this kind is offered in, in bars. A song is long
  /// enough to have parts, and the others are something to loop.
  List<int> get barChoices {
    return this == song ? const [16, 32] : const [2, 4, 8];
  }
}

/// One request. [words] is the player's own line about the sound.
class CreateAsk {
  const CreateAsk({
    required this.kind,
    required this.keyName,
    required this.tempoBpm,
    required this.level,
    required this.bars,
    required this.feel,
    required this.techniques,
    required this.words,
  });

  final CreateKind kind;
  final String keyName;
  final int tempoBpm;
  final SongLevel level;
  final int bars;
  final BandFeel feel;
  final Set<TechniqueKind> techniques;
  final String words;
}

/// One request for the AI, as it leaves the machine.
class CreateRequest {
  const CreateRequest(
    this.prompt, {
    this.secondTry = false,
    this.wholeSong = false,
  });

  final String prompt;

  /// The one retry of a reply that could not be played. The site lets
  /// it ride on the generation the first try took.
  final bool secondTry;

  /// A whole song asked for by name. The site gives the reply more
  /// room, and its own choice of model.
  final bool wholeSong;
}

/// Sends a request and comes back with the reply. It throws a
/// [CreateFailure] when there is no reply to give. The real one talks
/// to riffster.xyz. A test passes its own, so nothing here touches the
/// network.
typedef CreateSend = Future<String> Function(CreateRequest request);

/// Why a request got no reply, in words for the player.
class CreateFailure implements Exception {
  const CreateFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The line of a prompt that says which neck the notes have to fit.
///
/// The range is the one [placeOnNeck] can place, so a reply that
/// follows this line is a reply the checker keeps.
String neckLine(Instrument instrument) {
  final range = placedRange(instrument);
  final name = instrument.label.toLowerCase();
  return 'It is for a ${instrument.stringCount}-string $name in standard '
      'tuning. Every note is from ${pitchName(range.lowest)} up to '
      '${pitchName(range.highest)}, and nothing outside that.';
}

/// The line of a prompt that carries the player's own words, as typed.
/// What may be asked for is between the player and the AI. Nothing
/// here adds to it or takes from it.
String playerLine(String words) {
  final typed = words.trim();
  return 'The player said: ${typed.isEmpty ? 'No extra description.' : typed}';
}

/// The end of every prompt: the shape a reply has to have, which is
/// the shape [checkCreateReply] reads.
///
/// [feel] is the feel the band is to play. Without one the AI picks,
/// and is told the names it can pick from. With [tempoLine] the reply
/// also says how fast the song is, for a song the AI knows and the
/// player has not given a tempo for.
String replyRules(SongLevel level, {BandFeel? feel, bool tempoLine = false}) {
  final feels = BandFeel.values.map((feel) => feel.name).join(' ');
  return '''
Reply in exactly this shape and no other words:

${tempoLine ? 'TEMPO 96\n' : ''}FEEL ${feel?.name ?? 'rock'}
CHORDS E5 | A5
RIFF
E2:1 G2:1 A2:2 | E2:4

${tempoLine ? 'TEMPO is the speed of the song in beats a minute, a whole number.\n' : ''}${feel == null ? 'FEEL is one of: $feels\n' : ''}CHORDS is what the band plays, a bar at a time with | between bars, for as many bars as the riff. A chord is a root and one of: nothing, m, 5, 7, m7, maj7.
Note names are like E2 or Bb3. A length is beats: 1, .5, .25, or a fraction 2/3. `-` is a rest. `|` ends a bar, and every bar holds exactly 4 beats.
A technique, when you use one, goes after the length with @: h p t ls ss b1 b2 b3 ~ tp > pm x
You can join them, as in @b2~ or @h,pm
${level.name} may use only the techniques that level keeps. Easy is plain notes. Medium may use h, p, ls, ss, pm, and >. Hard may use any of the codes.
If you will not write this, reply with the one word DECLINED, then your reason, and nothing else.
''';
}

/// The words sent to the AI for a new line, for the instrument in hand.
String createPrompt(CreateAsk ask, {required Instrument instrument}) {
  final wanted = ask.techniques.isEmpty
      ? 'no particular technique'
      : ask.techniques.map((kind) => kind.title).join(', ');
  final shape = ask.kind == CreateKind.song
      ? 'Give it the shape of a song: a part that sets it up, a part that '
            'lifts, and an ending.\n'
      : '';
  return '''
Write an original ${instrument.label.toLowerCase()} ${ask.kind.name} in ${ask.keyName}.
${neckLine(instrument)}
Tempo ${ask.tempoBpm}. ${ask.level.label} level. ${ask.bars} bars of 4 beats.
Feel: ${ask.feel.name}. Feature: $wanted.
$shape${playerLine(ask.words)}

${replyRules(ask.level, feel: ask.feel)}''';
}

/// A reply that became a song, or a plain reason it did not.
class CheckedRiff {
  const CheckedRiff.song(this.song) : problem = null;
  const CheckedRiff.problem(this.problem) : song = null;

  final TabSong? song;
  final String? problem;
}

/// Reads a reply and refuses it unless every bar, fret, and technique
/// can be played. A bad reply is a problem, never half a song.
///
/// [title] is what the song is called. With [bars], the reply has to
/// be exactly that many bars long, for a line that has to sit over a
/// chart that is already written.
///
/// Without [tempoBpm] the tempo is the reply's own `TEMPO` line, for a
/// song the AI knows the speed of. With [foldOntoBass], a note off the
/// bass neck is moved by octaves until it is on it, and is not a
/// reason to refuse. [bassPlaysTheLine] is false for a tune, which
/// wants the band's bass on the chords and not doubling it.
CheckedRiff checkCreateReply(
  String reply, {
  required Instrument instrument,
  required SongLevel level,
  int? tempoBpm,
  String title = 'Created',
  int? bars,
  bool foldOntoBass = false,
  bool bassPlaysTheLine = true,
}) {
  final read = _parts(reply);
  if (read == null) {
    return const CheckedRiff.problem(
      'The reply was not a feel, a chord chart, and a riff.',
    );
  }
  final tempo = tempoBpm ?? read.tempo;
  if (tempo == null) {
    return const CheckedRiff.problem(
      'The reply did not say how fast the song is.',
    );
  }
  // Only a tempo the reply named is doubted. One that was passed in
  // is the tempo of a song that is already being played.
  if (tempoBpm == null && (tempo < _slowest || tempo > _fastest)) {
    return const CheckedRiff.problem(
      'The reply gave a tempo no song is played at.',
    );
  }
  final BandFeel feel;
  try {
    feel = _feel(read.feel);
  } on FormatException {
    return const CheckedRiff.problem('The feel was not one this app knows.');
  }
  final ({List<Pitch> pitches, List<SongBar> bars}) parsed;
  try {
    parsed = readRiffText(read.riff, tempoBpm: tempo);
  } on FormatException catch (error) {
    return CheckedRiff.problem(error.message);
  }
  if (parsed.pitches.isEmpty) {
    return const CheckedRiff.problem('The riff had no notes.');
  }
  final count = parsed.bars.length;
  if (bars != null && count != bars) {
    return CheckedRiff.problem(
      'The reply was $count ${count == 1 ? 'bar' : 'bars'} long, and it '
      'has to be $bars.',
    );
  }
  final List<TabNote> placed;
  try {
    placed = assignPositionFingers(
      placeOnNeck(
        foldOntoBass ? foldedOntoBass(parsed.pitches) : parsed.pitches,
        instrument: instrument,
      ),
      instrument: instrument,
    );
  } on ArgumentError catch (error) {
    // A pitch off the neck is named, so a second try can fix it:
    // "E4 is not on the bass neck".
    final value = error.invalidValue;
    final what = value is int ? pitchName(value) : 'A technique';
    return CheckedRiff.problem('$what ${error.message}.');
  }
  final playable = _playable(placed, level);
  if (playable != null) return CheckedRiff.problem(playable);
  final song = TabSong(
    title: title,
    tempoBpm: tempo,
    instrument: instrument,
    bars: parsed.bars,
    band: BandChart(
      feel: feel,
      chords: read.chords,
      bassPlaysTheLine: bassPlaysTheLine,
    ),
    notes: placed,
  );
  try {
    bandFor(song, seat: BandSeat.rhythm);
  } on FormatException catch (error) {
    return CheckedRiff.problem(error.message);
  }
  return CheckedRiff.song(song);
}

/// Asks for a new line, named after its kind and key. [send] is passed
/// in so a test never touches the network.
Future<CheckedRiff> askForRiff({
  required CreateSend send,
  required CreateAsk ask,
  required Instrument instrument,
}) {
  return askTwice(
    send: send,
    prompt: createPrompt(ask, instrument: instrument),
    check: (reply) => checkCreateReply(
      reply,
      instrument: instrument,
      tempoBpm: ask.tempoBpm,
      level: ask.level,
      title: '${ask.kind.label} in ${ask.keyName}',
    ),
  );
}

/// Sends [prompt], and once more if [check] refuses the reply. The
/// second try is told what was wrong with the first. A second refusal
/// is a plain message.
///
/// Every kind of request goes through here, each with its own prompt
/// and its own check, so "ask, check, ask again" is written once.
/// [wholeSong] is passed on with both tries.
Future<CheckedRiff> askTwice({
  required CreateSend send,
  required String prompt,
  required CheckedRiff Function(String reply) check,
  bool wholeSong = false,
}) async {
  final first = check(await send(CreateRequest(prompt, wholeSong: wholeSong)));
  if (first.song != null) return first;
  final second = check(
    await send(
      CreateRequest(
        '$prompt\nThe last reply was refused: ${first.problem}\nReply again in the same shape.',
        secondTry: true,
        wholeSong: wholeSong,
      ),
    ),
  );
  if (second.song != null) return second;
  return const CheckedRiff.problem(
    'That one could not be played. Try a different request.',
  );
}

/// The slowest and fastest tempo a reply may name. Outside these it is
/// a slip of the pen and not a song.
const _slowest = 40;
const _fastest = 240;

({String feel, String chords, String riff, int? tempo})? _parts(String reply) {
  String? feel;
  String? chords;
  int? tempo;
  final riff = StringBuffer();
  var inRiff = false;
  for (final raw in reply.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('TEMPO ')) {
      tempo = int.tryParse(line.substring(6).trim());
      inRiff = false;
    } else if (line.startsWith('FEEL ')) {
      feel = line.substring(5).trim();
      inRiff = false;
    } else if (line.startsWith('CHORDS ')) {
      chords = line.substring(7).trim();
      inRiff = false;
    } else if (line == 'RIFF') {
      inRiff = true;
    } else if (inRiff) {
      riff.write('$line ');
    }
  }
  if (feel == null || chords == null || riff.isEmpty) return null;
  return (feel: feel, chords: chords, riff: riff.toString(), tempo: tempo);
}

BandFeel _feel(String name) {
  for (final feel in BandFeel.values) {
    if (feel.name == name) return feel;
  }
  throw FormatException('Not a feel', name);
}

/// Null when every note can be played at [level].
String? _playable(List<TabNote> notes, SongLevel level) {
  TabNote? before;
  for (final note in notes) {
    if (note.fret < 0 || note.fret > topPlacedFret) {
      return 'A note sits off the neck.';
    }
    final technique = note.technique;
    if (technique == null) {
      before = note;
      continue;
    }
    if (level == SongLevel.easy) {
      return 'Easy is plain notes, and this reply used a technique.';
    }
    if (level == SongLevel.medium && !_mediumAllows(technique)) {
      return 'Medium does not use that technique.';
    }
    if (technique.needsAFret && note.fret == 0) {
      return 'A bend or a vibrato landed on an open string.';
    }
    if (technique.staysOnTheString) {
      if (before == null || before.string != note.string) {
        return 'A hammer-on, pull-off, or slide changed string.';
      }
      final rise = note.fret - before.fret;
      final attack = technique.attack;
      if (attack == Attack.hammerOn && rise <= 0) {
        return 'A hammer-on did not go up the string.';
      }
      if (attack == Attack.pullOff && rise >= 0) {
        return 'A pull-off did not go down the string.';
      }
      if ((attack == Attack.legatoSlide || attack == Attack.shiftSlide) &&
          rise == 0) {
        return 'A slide did not change fret.';
      }
    }
    before = note;
  }
  return null;
}

bool _mediumAllows(Technique technique) {
  final attackOk = switch (technique.attack) {
    Attack.picked ||
    Attack.hammerOn ||
    Attack.pullOff ||
    Attack.legatoSlide ||
    Attack.shiftSlide => true,
    Attack.tap => false,
  };
  if (!attackOk || technique.bend != null) return false;
  for (final mark in technique.marks) {
    final kept = switch (mark) {
      NoteMark.palmMute || NoteMark.accent => true,
      NoteMark.vibrato ||
      NoteMark.tremoloPicking ||
      NoteMark.dead ||
      NoteMark.letRing ||
      NoteMark.staccato ||
      NoteMark.ghost ||
      NoteMark.naturalHarmonic ||
      NoteMark.pinchHarmonic ||
      NoteMark.trill => false,
    };
    if (!kept) return false;
  }
  return true;
}
