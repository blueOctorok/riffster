import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/music/create_riff.dart';
import 'package:riffster/music/song_level.dart';
import 'package:riffster/models/band_chart.dart';

void main() {
  test('the prompt forbids copying a named song', () {
    final prompt = createPrompt(
      const CreateAsk(
        kind: CreateKind.riff,
        keyName: 'E',
        tempoBpm: 100,
        level: SongLevel.easy,
        bars: 4,
        feel: BandFeel.rock,
        techniques: {},
        words: 'something with room',
      ),
      instrument: Instrument.guitar,
    );
    expect(prompt, contains('Never copy a named song'));
    expect(prompt, contains('melody'));
  });

  test('a reply that does not add up is refused, and a good one plays', () {
    final refused = checkCreateReply(
      '''
FEEL rock
CHORDS E5 | A5
RIFF
E2:1 G2:1 | A2:1
''',
      instrument: Instrument.guitar,
      tempoBpm: 100,
      level: SongLevel.easy,
    );
    expect(refused.song, isNull);
    expect(refused.problem, contains('Bar'));

    final kept = checkCreateReply(
      '''
FEEL rock
CHORDS E5 | A5
RIFF
E2:1 G2:1 A2:1 B2:1 | A2:1 G2:1 E2:2
''',
      instrument: Instrument.guitar,
      tempoBpm: 100,
      level: SongLevel.easy,
    );
    expect(kept.problem, isNull);
    expect(kept.song!.notes, isNotEmpty);
    expect(kept.song!.band, isNotNull);
  });

  test(
    'a bad reply is asked for once more, then refused in plain words',
    () async {
      final requests = <CreateRequest>[];
      final checked = await askForRiff(
        instrument: Instrument.guitar,
        ask: const CreateAsk(
          kind: CreateKind.lick,
          keyName: 'A',
          tempoBpm: 80,
          level: SongLevel.hard,
          bars: 2,
          feel: BandFeel.rock,
          techniques: {},
          words: '',
        ),
        send: (request) async {
          requests.add(request);
          if (requests.length == 1) return 'not music';
          return '''
FEEL rock
CHORDS A5 | A5
RIFF
A2:2 E2:2 | A2:4
''';
        },
      );
      expect(requests, hasLength(2));
      expect(checked.song, isNotNull);
      // The second try says so, which is how the site knows not to
      // count it again, and it carries what was wrong with the first.
      expect(requests.first.secondTry, isFalse);
      expect(requests.last.secondTry, isTrue);
      expect(requests.last.prompt, startsWith(requests.first.prompt));
      expect(
        requests.last.prompt,
        contains(
          'The last reply was refused: '
          'The reply was not a feel, a chord chart, and a riff.',
        ),
      );

      final refused = await askForRiff(
        instrument: Instrument.guitar,
        ask: const CreateAsk(
          kind: CreateKind.lick,
          keyName: 'A',
          tempoBpm: 80,
          level: SongLevel.hard,
          bars: 2,
          feel: BandFeel.rock,
          techniques: {},
          words: '',
        ),
        send: (request) async => 'still not music',
      );
      expect(refused.song, isNull);
      expect(
        refused.problem,
        'That one could not be played. Try a different request.',
      );
    },
  );
}
