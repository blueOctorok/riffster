import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/music/create_riff.dart';
import 'package:riffster/music/place_on_neck.dart';
import 'package:riffster/music/song_by_name.dart';
import 'package:riffster/music/song_level.dart';

// The song and the artist here are made up. No test names a real song,
// and the replies are canned, so nothing is asked of anyone.

NamedSongAsk _ask({
  NamedLine line = NamedLine.version,
  String artist = 'The Nobodies',
  String words = '',
  SongLevel level = SongLevel.medium,
}) {
  return NamedSongAsk(
    song: ' Made Up Song ',
    artist: artist,
    line: line,
    level: level,
    words: words,
  );
}

const _reply = 'TEMPO 92\nFEEL soul\nCHORDS Em | Am\nRIFF\nE2:4 | A2:2 B2:2';

/// Sends [ask] with [replies] in order, and hands back every request
/// with what came of it.
Future<(List<CreateRequest> requests, CheckedRiff checked)> _asked(
  NamedSongAsk ask,
  List<String> replies, {
  Instrument instrument = Instrument.bass,
}) async {
  final requests = <CreateRequest>[];
  final left = [...replies];
  final checked = await askForNamedSong(
    ask: ask,
    instrument: instrument,
    send: (request) async {
      requests.add(request);
      return left.removeAt(0);
    },
  );
  return (requests, checked);
}

void main() {
  test('a bass version asks for the tune of the whole song on the bass', () {
    final prompt = songByNamePrompt(
      _ask(words: 'just the chorus'),
      instrument: Instrument.bass,
    );

    expect(
      prompt,
      contains(
        'Write "Made Up Song" by The Nobodies as a bass version: a lead '
        'arrangement of the whole song, where the bass carries the tune.',
      ),
    );
    expect(prompt, contains('the hook in the intro'));
    expect(prompt, contains('the sung tune in the verses and the choruses'));
    expect(prompt, contains('the solo or the break where the record has one'));
    expect(prompt, contains('Never drop out to wait for a singer.'));
    expect(prompt, contains('4-string bass'));
    expect(prompt, contains('Medium level.'));
    expect(prompt, contains('The player said: just the chorus\n'));
    // The reply says how fast the song is.
    expect(prompt, contains('TEMPO 96\nFEEL rock\n'));
    expect(prompt, contains('DECLINED'));
    // Nothing asks for the tune to be altered.
    expect(prompt, isNot(contains('different')));
    expect(prompt, isNot(contains('original')));
  });

  test('a part asks for the line on the record', () {
    final prompt = songByNamePrompt(
      _ask(line: NamedLine.part, artist: '  '),
      instrument: Instrument.guitar,
    );

    expect(
      prompt,
      contains(
        'Write the guitar part of "Made Up Song": the line the guitar '
        'plays on the record, for the whole song.',
      ),
    );
    // No artist was given, so none is named.
    expect(prompt, isNot(contains(' by ')));
    expect(prompt, isNot(contains('carries the tune')));
    expect(prompt, contains('6-string guitar'));
  });

  test('the two choices are named for the instrument in hand', () {
    expect(
      [for (final line in NamedLine.values) line.labelFor(Instrument.bass)],
      ['Bass version', 'Bass part'],
    );
    expect(
      [for (final line in NamedLine.values) line.labelFor(Instrument.guitar)],
      ['Guitar version', 'Guitar part'],
    );
  });

  test('the reply sets the tempo, and the song is named for what it '
      'is', () async {
    final (requests, checked) = await _asked(_ask(), [_reply]);

    // Marked as a whole song, which is what gives the reply its room.
    expect(requests.single.wholeSong, isTrue);
    final song = checked.song!;
    expect(song.title, 'Made Up Song — bass version');
    expect(song.tempoBpm, 92);
    expect(song.instrument, Instrument.bass);
    expect(song.bars, hasLength(2));
    // 92 to the minute: four beats are 2609 ms.
    expect(song.bars.first.endMs, 2609);
    // The band comes from the chords in the reply.
    expect(song.band!.feel, BandFeel.soul);
    expect(song.band!.chords, 'Em | Am');
    // The player has the tune, so the band's bass stays on the chords.
    expect(song.band!.bassPlaysTheLine, isFalse);

    final (_, part) = await _asked(_ask(line: NamedLine.part), [
      _reply,
    ], instrument: Instrument.guitar);
    expect(part.song!.title, 'Made Up Song — guitar part');
    expect(part.song!.instrument, Instrument.guitar);
  });

  test('a bass version folds a tune sung above the neck onto it', () async {
    // E4 and G4 are above anything a four-string bass is given.
    const sungHigh = 'TEMPO 100\nFEEL rock\nCHORDS Em\nRIFF\nE4:2 G4:2';
    final range = placedRange(Instrument.bass);

    final (requests, checked) = await _asked(_ask(), [sungHigh]);
    expect(requests, hasLength(1));
    final notes = checked.song!.notes;
    // The same two note names, an octave or more down.
    expect(notes.map((note) => note.midi % 12), [4, 7]);
    for (final note in notes) {
      expect(note.midi, inInclusiveRange(range.lowest, range.highest));
    }
    // The tune keeps its shape: G is still above E.
    expect(notes.last.midi, greaterThan(notes.first.midi));

    // The part on the record is not folded. A note off the neck there
    // is a wrong note, and the second try is told so.
    final (again, refused) = await _asked(_ask(line: NamedLine.part), [
      sungHigh,
      sungHigh,
    ]);
    expect(refused.song, isNull);
    expect(again.last.secondTry, isTrue);
    expect(again.last.wholeSong, isTrue);
    expect(
      again.last.prompt,
      contains('The last reply was refused: E4 is not on the bass neck.'),
    );
  });

  test(
    'one bad bar refuses the reply, and the second try is told which',
    () async {
      final (requests, checked) = await _asked(_ask(), [
        'TEMPO 92\nFEEL soul\nCHORDS Em | Am\nRIFF\nE2:4 | A2:2 B2:1.5',
        _reply,
      ]);

      expect(requests, hasLength(2));
      expect(
        requests.last.prompt,
        contains('The last reply was refused: Bar 2 holds 3.5 beats, not 4'),
      );
      expect(checked.song!.bars, hasLength(2));
    },
  );

  test('a reply with no tempo, or a tempo no song has, is refused', () async {
    const noTempo = 'FEEL soul\nCHORDS Em\nRIFF\nE2:4';
    final (requests, checked) = await _asked(_ask(), [
      noTempo,
      'TEMPO 900\n$noTempo',
    ]);

    expect(checked.song, isNull);
    expect(
      requests.last.prompt,
      contains('The reply did not say how fast the song is.'),
    );
    expect(
      checkCreateReply(
        'TEMPO 900\n$noTempo',
        instrument: Instrument.bass,
        level: SongLevel.easy,
      ).problem,
      'The reply gave a tempo no song is played at.',
    );
    // A tempo that is passed in is the song's own, and is not doubted.
    expect(
      checkCreateReply(
        noTempo,
        instrument: Instrument.bass,
        level: SongLevel.easy,
        tempoBpm: 300,
      ).song,
      isNotNull,
    );
  });
}
