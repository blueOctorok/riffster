import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/music/create_riff.dart';
import 'package:riffster/music/song_level.dart';
import 'package:riffster/models/band_chart.dart';

void main() {
  // This was 'the prompt forbids copying a named song'. That rule is
  // gone: what may be asked for is between the player and the AI.
  test('the prompt carries the player\'s words as typed, and the AI can '
      'decline', () {
    const typed = 'like the one from the made-up film, but slower';
    final prompt = createPrompt(
      const CreateAsk(
        kind: CreateKind.riff,
        keyName: 'E',
        tempoBpm: 100,
        level: SongLevel.easy,
        bars: 4,
        feel: BandFeel.rock,
        techniques: {},
        words: '  $typed ',
      ),
      instrument: Instrument.guitar,
    );
    expect(prompt, contains('The player said: $typed\n'));
    // Nothing of ours is added about what the player may ask for.
    expect(prompt, isNot(contains('copy')));
    expect(prompt, isNot(contains('named song')));
    // Saying no is the AI's to do, in a shape the site can read.
    expect(
      prompt,
      contains(
        'If you will not write this, reply with the one word DECLINED, '
        'then your reason, and nothing else.',
      ),
    );
  });

  test('a song is 16 or 32 bars, and is asked for as a song', () {
    expect(CreateKind.song.barChoices, [16, 32]);
    expect(CreateKind.riff.barChoices, [2, 4, 8]);

    final prompt = createPrompt(
      const CreateAsk(
        kind: CreateKind.song,
        keyName: 'Am',
        tempoBpm: 120,
        level: SongLevel.medium,
        bars: 32,
        feel: BandFeel.soul,
        techniques: {},
        words: '',
      ),
      instrument: Instrument.bass,
    );
    expect(prompt, contains('Write an original bass song in Am.'));
    expect(prompt, contains('32 bars of 4 beats.'));
    expect(prompt, contains('Give it the shape of a song'));
  });

  test('a reply of the wrong length is refused when the length is set', () {
    const reply = 'FEEL rock\nCHORDS E5 | A5\nRIFF\nE2:4 | A2:4';
    CheckedRiff check(int bars) {
      return checkCreateReply(
        reply,
        instrument: Instrument.guitar,
        tempoBpm: 100,
        level: SongLevel.easy,
        title: 'Two bars',
        bars: bars,
      );
    }

    expect(check(2).song!.title, 'Two bars');
    expect(check(4).problem, 'The reply was 2 bars long, and it has to be 4.');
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
      // Named after what was asked for.
      expect(checked.song!.title, 'Lick in A');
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
