import '../models/instrument.dart';
import 'create_riff.dart';
import 'song_level.dart';

/// Which line of a named song is wanted.
enum NamedLine {
  /// A lead arrangement: the instrument in hand carries the tune of
  /// the whole song.
  version,

  /// The line that instrument plays on the record.
  part;

  /// What the form calls it, as in "Bass version".
  String labelFor(Instrument instrument) => '${instrument.label} $name';
}

/// A request for a song the player names. [words] is the player's own
/// line, for "just the chorus" or "in a lower key".
class NamedSongAsk {
  const NamedSongAsk({
    required this.song,
    required this.artist,
    required this.line,
    required this.level,
    required this.words,
  });

  final String song;
  final String artist;
  final NamedLine line;
  final SongLevel level;
  final String words;
}

/// The words sent to the AI for a song by name, for the instrument in
/// hand. Nothing here asks for the tune to be changed. The key, the
/// tempo, and the chords are the song's own, and the reply says the
/// tempo, because the AI knows it and the player should not have to.
String songByNamePrompt(NamedSongAsk ask, {required Instrument instrument}) {
  final name = instrument.label.toLowerCase();
  final artist = ask.artist.trim();
  final song = '"${ask.song.trim()}"${artist.isEmpty ? '' : ' by $artist'}';
  final wanted = switch (ask.line) {
    NamedLine.version =>
      'Write $song as a $name version: a lead arrangement of the whole '
          'song, where the $name carries the tune.\n'
          'Play the hook in the intro, the sung tune in the verses and the '
          'choruses, and the solo or the break where the record has one. '
          'Never drop out to wait for a singer. Write it to sit well on '
          'this neck.',
    NamedLine.part =>
      'Write the $name part of $song: the line the $name plays on the '
          'record, for the whole song.',
  };
  return '''
$wanted
${neckLine(instrument)}
${ask.level.label} level. Bars of 4 beats, as many as the song has.
Use the song's own key, tempo, and chords, so the band can play under it, unless the player asks otherwise.
${playerLine(ask.words)}

${replyRules(ask.level, tempoLine: true)}''';
}

/// Asks for a song by name, and names what comes back after the song
/// and the line, as in "Made Up Song — bass version".
///
/// The request is marked as a whole song, so the site gives the reply
/// room for about 120 bars. A bass version is folded onto the neck by
/// octaves, because a sung tune is written higher than a bass goes.
Future<CheckedRiff> askForNamedSong({
  required CreateSend send,
  required NamedSongAsk ask,
  required Instrument instrument,
}) {
  final name = instrument.label.toLowerCase();
  return askTwice(
    send: send,
    wholeSong: true,
    prompt: songByNamePrompt(ask, instrument: instrument),
    check: (reply) => checkCreateReply(
      reply,
      instrument: instrument,
      level: ask.level,
      title: '${ask.song.trim()} — $name ${ask.line.name}',
      foldOntoBass:
          instrument == Instrument.bass && ask.line == NamedLine.version,
      // The player has the tune. The band's bass stays on the chords.
      bassPlaysTheLine: false,
    ),
  );
}
