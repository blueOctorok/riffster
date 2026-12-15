import 'dart:math' as math;

import '../models/band_chart.dart';
import '../models/tab_song.dart';
import 'create_riff.dart';
import 'riff_text.dart';
import 'song_level.dart';

/// One thing the AI can do with a song that is already open.
enum SongAssist {
  more(label: 'Continue', suffix: 'continued'),
  easier(label: 'Easier', suffix: 'easier');

  const SongAssist({required this.label, required this.suffix});

  final String label;

  /// What goes after the song's name to name the result.
  final String suffix;
}

/// What an assist is asked about. [level] and [bars] are what the
/// Create form shows.
class AssistAsk {
  const AssistAsk({
    required this.song,
    required this.level,
    required this.bars,
  });

  final TabSong song;
  final SongLevel level;

  /// How many bars to add, for an assist that adds any.
  final int bars;
}

/// Why [assist] cannot be done with [song], in words for the player.
/// Null when it can.
String? whyNot(SongAssist assist, TabSong song) {
  return switch (assist) {
    SongAssist.more => _notInFour(song),
    SongAssist.easier => _notInFour(song) ?? _notOneLine(song),
  };
}

/// Asks for [assist] and comes back with the finished song, named
/// after the song it was made from.
Future<CheckedRiff> askForAssist({
  required CreateSend send,
  required SongAssist assist,
  required AssistAsk ask,
}) async {
  final song = ask.song;
  final checked = await switch (assist) {
    SongAssist.more => askForMoreBars(
      send: send,
      song: song,
      bars: ask.bars,
      level: ask.level,
    ).then((more) => _mapped(more, (more) => joined(song, more))),
    SongAssist.easier => _askForRework(send, song, _easierAsk, SongLevel.easy),
  };
  return _mapped(
    checked,
    (made) => made.withTitle('${song.title}, ${assist.suffix}'),
  );
}

/// Asks for the [bars] bars that come after [song]. What comes back is
/// only the new bars, starting at zero.
Future<CheckedRiff> askForMoreBars({
  required CreateSend send,
  required TabSong song,
  required int bars,
  required SongLevel level,
}) {
  return askTwice(
    send: send,
    prompt: continuePrompt(song, bars: bars, level: level),
    check: (reply) => checkCreateReply(
      reply,
      instrument: song.instrument,
      tempoBpm: _tempoAtEnd(song),
      level: level,
    ),
  );
}

/// How many bars of a song go along as the lead-in to what comes next.
/// Eight is enough to hear the key and the style, and short enough
/// that a long song costs no more to continue than a short one.
const _leadInBars = 8;

/// The words sent to the AI to carry [song] on for [bars] more bars.
String continuePrompt(
  TabSong song, {
  required int bars,
  required SongLevel level,
}) {
  final from = math.max(0, song.bars.length - _leadInBars);
  final name = song.instrument.label.toLowerCase();
  return '''
Write the next $bars bars of this $name line. They follow on from the bars below, in the same key and the same style.
${neckLine(song.instrument)}
Tempo ${_tempoAtEnd(song)}. ${level.label} level. $bars bars of 4 beats.
${_bandLine(song, fromBar: from)}The last ${song.bars.length - from} bars so far:
${writeRiffText(song, fromBar: from)}

Write only the new bars. Do not write the bars above again.

${replyRules(level, feel: song.band?.feel)}''';
}

/// The longest song that is sent whole. Past this the reply would not
/// fit in what the site lets the AI write for one generation.
const _longestWhole = 32;

const _easierAsk =
    'Rewrite this line so it is easier to play. Use fewer notes: keep '
    'the ones that carry the tune and drop the ones between. Use no '
    'techniques.';

/// The words sent to the AI to write [song] again. [ask] is the one
/// sentence that says how, and [level] is what the reply is held to.
/// The whole line goes out, with what the band plays under it.
String reworkPrompt(TabSong song, String ask, SongLevel level) {
  final bars = song.bars.length;
  return '''
$ask
Keep the same $bars bars, the same key, and the same chords.
${neckLine(song.instrument)}
Tempo ${song.tempoBpm}. ${level.label} level. $bars bars of 4 beats.
${_bandLine(song, fromBar: 0)}The line:
${writeRiffText(song)}

${replyRules(level, feel: song.band?.feel)}''';
}

/// Asks for [song] written again. The reply has to be as many bars as
/// the song, because it is played over the song's own band, which is
/// carried over as it is.
Future<CheckedRiff> _askForRework(
  CreateSend send,
  TabSong song,
  String ask,
  SongLevel level,
) async {
  final checked = await askTwice(
    send: send,
    prompt: reworkPrompt(song, ask, level),
    check: (reply) => checkCreateReply(
      reply,
      instrument: song.instrument,
      tempoBpm: song.tempoBpm,
      level: level,
      bars: song.bars.length,
    ),
  );
  return _mapped(
    checked,
    (made) => TabSong(
      title: song.title,
      tempoBpm: made.tempoBpm,
      instrument: made.instrument,
      notes: made.notes,
      bars: made.bars,
      band: song.band,
    ),
  );
}

/// [song] with [more] on the end. [more] starts at zero, so its notes
/// and bars are moved to where [song] stops.
///
/// The two charts are written out bar by bar before they are joined. A
/// chart may be shorter than its song and start over, and joined as
/// they stand the second one would begin in the wrong bar.
TabSong joined(TabSong song, TabSong more) {
  final shift = song.bars.last.endMs - more.bars.first.startMs;
  final band = song.band;
  final moreBand = more.band;
  return TabSong(
    title: song.title,
    tempoBpm: song.tempoBpm,
    instrument: song.instrument,
    notes: [...song.notes, for (final note in more.notes) note.laterBy(shift)],
    bars: [
      ...song.bars,
      for (final bar in more.bars)
        SongBar(
          startMs: bar.startMs + shift,
          endMs: bar.endMs + shift,
          beats: bar.beats,
        ),
    ],
    // A song that had no band still has none. Half a song with a band
    // would be a band that walks in partway through.
    band: band == null || moreBand == null
        ? band
        : BandChart(
            feel: band.feel,
            bassPlaysTheLine: band.bassPlaysTheLine,
            chords: [
              ...chartBars(band.chords, song.bars.length),
              ...chartBars(moreBand.chords, more.bars.length),
            ].join(' | '),
          ),
  );
}

/// Riff text is bars of four beats, so that is all that can be sent.
String? _notInFour(TabSong song) {
  if (song.bars.isEmpty) return 'This song has no bar lines.';
  if (song.bars.any((bar) => bar.beats != 4)) {
    return 'This song is not in four beats.';
  }
  return null;
}

/// Riff text is one note at a time, so a chord would go out as its top
/// note alone, and come back as a different song. And the whole line
/// has to fit in one reply.
String? _notOneLine(TabSong song) {
  final times = <int>{};
  for (final note in song.notes) {
    if (!times.add(note.timeMs)) {
      return 'This song has chords. The AI reads one note at a time.';
    }
  }
  if (song.bars.length > _longestWhole) {
    return 'This song is longer than $_longestWhole bars.';
  }
  return null;
}

/// The tempo of the last bar. A file can change tempo on the way, and
/// what comes next follows on from where the song ends.
int _tempoAtEnd(TabSong song) {
  final last = song.bars.last;
  return (last.beats * 60000 / (last.endMs - last.startMs)).round();
}

/// What the band plays from [fromBar] on, as a line of a prompt. Empty
/// for a song with no band.
String _bandLine(TabSong song, {required int fromBar}) {
  final band = song.band;
  if (band == null) return '';
  final chords = chartBars(band.chords, song.bars.length).sublist(fromBar);
  return 'The band plays ${band.feel.name}. '
      'The chords under those bars: ${chords.join(' | ')}\n';
}

CheckedRiff _mapped(CheckedRiff checked, TabSong Function(TabSong) make) {
  final song = checked.song;
  return song == null ? checked : CheckedRiff.song(make(song));
}
