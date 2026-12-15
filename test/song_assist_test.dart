import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/music/chord_catalog.dart';
import 'package:riffster/music/chord_lane.dart';
import 'package:riffster/music/create_riff.dart';
import 'package:riffster/music/lane_draft.dart';
import 'package:riffster/music/song_assist.dart';
import 'package:riffster/music/song_level.dart';

/// A made-up song from a reply, the way Create makes one.
TabSong _song(
  String riff, {
  String chords = 'E5 | A5',
  Instrument instrument = Instrument.guitar,
  int tempoBpm = 100,
}) {
  return checkCreateReply(
    'FEEL funk\nCHORDS $chords\nRIFF\n$riff',
    instrument: instrument,
    tempoBpm: tempoBpm,
    level: SongLevel.hard,
    title: 'Made up',
  ).song!;
}

/// [song] as the Create form would ask about it.
AssistAsk _about(
  TabSong song, {
  SongLevel level = SongLevel.medium,
  List<int> missedBars = const [],
}) {
  return AssistAsk(song: song, level: level, bars: 4, missedBars: missedBars);
}

/// Sends [assist] with one canned reply, and hands back the prompt
/// that went out with what came back.
Future<(String prompt, CheckedRiff checked)> _asked(
  SongAssist assist,
  AssistAsk ask,
  String reply,
) async {
  final prompts = <String>[];
  final checked = await askForAssist(
    assist: assist,
    ask: ask,
    send: (request) async {
      prompts.add(request.prompt);
      return reply;
    },
  );
  return (prompts.first, checked);
}

/// Ten bars, each a different note, so a bar can be told by its text.
const _tenBars =
    'C3:4 | D3:4 | E3:4 | F3:4 | G3:4 | A3:4 | B3:4 | C4:4 | D4:4 | E4:4';

void main() {
  test('Continue sends the last eight bars, and the chords under them', () {
    final song = _song(_tenBars);
    final prompt = continuePrompt(song, bars: 4, level: SongLevel.medium);

    expect(prompt, contains('Write the next 4 bars of this guitar line.'));
    expect(prompt, contains('Tempo 100. Medium level. 4 bars of 4 beats.'));
    expect(prompt, contains('6-string guitar'));
    expect(
      prompt,
      contains(
        'The last 8 bars so far:\n'
        'E3:4 | F3:4 | G3:4 | A3:4 | B3:4 | C4:4 | D4:4 | E4:4\n',
      ),
    );
    // The first two bars are not sent.
    expect(prompt, isNot(contains('C3:4 | D3:4')));
    // The chart is two bars and starts over, so bar three is E5 again.
    expect(
      prompt,
      contains(
        'The band plays funk. Its chords, a bar at a time: '
        'E5 | A5 | E5 | A5 | E5 | A5 | E5 | A5\n',
      ),
    );
    expect(prompt, contains('FEEL funk'));
    expect(prompt, contains('DECLINED'));
  });

  test('a short song is sent whole', () {
    final prompt = continuePrompt(
      _song('E2:4 | A2:4'),
      bars: 2,
      level: SongLevel.easy,
    );
    expect(prompt, contains('The last 2 bars so far:\nE2:4 | A2:4\n'));
  });

  test('new bars start where the song stops, with their own chords', () {
    // Three bars over a two-bar chart: the third bar is E5 again.
    final song = _song('E2:4 | A2:4 | E2:4');
    final more = _song('D3:2 D3:2 | G3:4', chords: 'D5 | G5');
    final whole = joined(song, more);

    final barMs = 4 * 60000 ~/ 100;
    expect(whole.bars, hasLength(5));
    expect(whole.bars[3].startMs, 3 * barMs);
    expect(whole.bars.last.endMs, 5 * barMs);
    expect(whole.notes, hasLength(6));
    expect(whole.notes[3].timeMs, 3 * barMs);
    expect(whole.notes.last.timeMs, 4 * barMs);
    // Joined as written, 'E5 | A5 | D5 | G5' would put D5 under bar
    // three, a bar early.
    expect(whole.band!.chords, 'E5 | A5 | E5 | D5 | G5');
    expect(whole.band!.feel, BandFeel.funk);
    expect(whole.tempoBpm, 100);
  });

  test('a song with no band is continued with no band', () {
    final plain = _song('E2:4').withCommonTimeBars();
    final alone = TabSong(
      title: plain.title,
      tempoBpm: plain.tempoBpm,
      notes: plain.notes,
      bars: plain.bars,
    );
    expect(joined(alone, _song('A2:4')).band, isNull);
    expect(
      continuePrompt(alone, bars: 2, level: SongLevel.easy),
      isNot(contains('The band plays')),
    );
  });

  test('Continue comes back as the song and its new bars, under a name of '
      'its own', () async {
    final song = _song('E2:4 | A2:4');
    final requests = <CreateRequest>[];
    final checked = await askForAssist(
      assist: SongAssist.more,
      ask: AssistAsk(song: song, level: SongLevel.easy, bars: 2),
      send: (request) async {
        requests.add(request);
        return 'FEEL rock\nCHORDS D5 | G5\nRIFF\nD3:4 | G3:4';
      },
    );

    expect(requests.single.prompt, contains('Write the next 2 bars'));
    final made = checked.song!;
    expect(made.title, 'Made up, continued');
    expect(made.bars, hasLength(4));
    expect(made.notes.map((note) => note.midi), [40, 45, 50, 55]);
    // The song keeps the feel it had. The reply's is not used.
    expect(made.band!.feel, BandFeel.funk);
    // The song it was made from is left as it was.
    expect(song.bars, hasLength(2));
  });

  test(
    'a reply that cannot be played is asked for again, then refused',
    () async {
      var sent = 0;
      final checked = await askForAssist(
        assist: SongAssist.more,
        ask: AssistAsk(song: _song('E2:4'), level: SongLevel.easy, bars: 2),
        send: (request) async {
          sent++;
          // A hammer-on, at a level that is plain notes.
          return 'FEEL rock\nCHORDS E5\nRIFF\nE2:2 G2:2@h';
        },
      );
      expect(sent, 2);
      expect(checked.song, isNull);
      expect(
        checked.problem,
        'That one could not be played. Try a different request.',
      );
    },
  );

  test('a song that is not in four beats says why it cannot be continued', () {
    expect(whyNot(SongAssist.more, _about(_song('E2:4'))), isNull);

    final draft = LaneDraft(instrument: Instrument.bass);
    expect(
      whyNot(SongAssist.more, _about(draft.song)),
      'This song has no bar lines.',
    );
    draft
      ..beatsPerBar = 3
      ..addNote(4, 0);
    expect(
      whyNot(SongAssist.more, _about(draft.song)),
      'This song is not in four beats.',
    );
  });

  group('Easier', () {
    const busy = 'E2:1 G2:1@h A2:1 B2:1 | A2:1/2 A2:1/2 G2:1 B2:2@~';

    test(
      'sends the whole line and its chords, and asks for fewer notes',
      () async {
        late final String prompt;
        await askForAssist(
          assist: SongAssist.easier,
          ask: AssistAsk(song: _song(busy), level: SongLevel.hard, bars: 8),
          send: (request) async {
            prompt = request.prompt;
            return 'FEEL funk\nCHORDS E5 | A5\nRIFF\nE2:4 | A2:4';
          },
        );

        expect(prompt, contains('easier to play'));
        expect(prompt, contains('Use no techniques.'));
        expect(
          prompt,
          contains('Keep the same 2 bars, the same key, and the same chords.'),
        );
        expect(prompt, contains('Tempo 100. Easy level. 2 bars of 4 beats.'));
        expect(
          prompt,
          contains(
            'The band plays funk. Its chords, a bar at a time: E5 | A5\n',
          ),
        );
        expect(prompt, contains('The line:\n$busy\n'));
      },
    );

    test('comes back with the same bars and the band it had, under a name '
        'of its own', () async {
      final song = _song(busy);
      final checked = await askForAssist(
        assist: SongAssist.easier,
        ask: AssistAsk(song: song, level: SongLevel.hard, bars: 8),
        // The reply names another feel and other chords. Neither is
        // used: the song keeps its own band.
        send: (request) async => 'FEEL rock\nCHORDS C | G\nRIFF\nE2:4 | A2:4',
      );

      final made = checked.song!;
      expect(made.title, 'Made up, easier');
      expect(made.bars, hasLength(2));
      expect(made.notes, hasLength(2));
      expect(made.band!.feel, BandFeel.funk);
      expect(made.band!.chords, 'E5 | A5');
      expect(made.band!.bassPlaysTheLine, song.band!.bassPlaysTheLine);
      // The song it was made from still has every note.
      expect(song.notes, hasLength(8));
    });

    test('is held to Easy, and to the length of the song', () async {
      final prompts = <String>[];
      final replies = [
        // One bar where there were two.
        'FEEL funk\nCHORDS E5\nRIFF\nE2:4',
        // The right length, with a hammer-on Easy does not have.
        'FEEL funk\nCHORDS E5 | A5\nRIFF\nE2:2 G2:2@h | A2:4',
      ];
      final checked = await askForAssist(
        assist: SongAssist.easier,
        ask: AssistAsk(song: _song(busy), level: SongLevel.hard, bars: 8),
        send: (request) async {
          prompts.add(request.prompt);
          return replies.removeAt(0);
        },
      );

      expect(checked.song, isNull);
      expect(
        prompts.last,
        contains(
          'The last reply was refused: '
          'The reply was 1 bar long, and it has to be 2.',
        ),
      );
    });

    test('is not offered for chords, a long song, or bars of three', () {
      expect(whyNot(SongAssist.easier, _about(_song(busy))), isNull);

      final chord = LaneDraft(instrument: Instrument.guitar)
        ..drop(
          LaneDrag.block(chordBlocks.firstWhere((block) => block.label == 'G')),
          0,
        );
      expect(
        whyNot(SongAssist.easier, _about(chord.song)),
        'This song has chords. The AI reads one note at a time.',
      );

      final long = _song([for (var bar = 0; bar < 33; bar++) 'E2:4'].join('|'));
      expect(
        whyNot(SongAssist.easier, _about(long)),
        'This song is longer than 32 bars.',
      );
      // It can still be continued, which only sends the last eight.
      expect(whyNot(SongAssist.more, _about(long)), isNull);

      final three = LaneDraft(instrument: Instrument.bass)
        ..beatsPerBar = 3
        ..addNote(4, 0);
      expect(
        whyNot(SongAssist.easier, _about(three.song)),
        'This song is not in four beats.',
      );
    });
  });

  group('Harder and Variation', () {
    const plain = 'E2:4 | A2:4';
    const withAHammer = 'FEEL rock\nCHORDS C\nRIFF\nE2:2 G2:2@h | A2:2 B2:2@~';

    test(
      'Harder is the same request with another sentence, held to Hard',
      () async {
        final (prompt, checked) = await _asked(
          SongAssist.harder,
          // The form says Easy. Harder does not listen to it.
          _about(_song(plain), level: SongLevel.easy),
          withAHammer,
        );

        expect(prompt, contains('harder to play'));
        expect(prompt, contains('Tempo 100. Hard level. 2 bars of 4 beats.'));
        expect(prompt, contains('The line:\n$plain\n'));
        final made = checked.song!;
        expect(made.title, 'Made up, harder');
        expect(
          made.notes.where((note) => note.technique != null),
          hasLength(2),
        );
        // Over the band the song already had.
        expect(made.band!.chords, 'E5 | A5');
      },
    );

    test('a variation is held to the level the form shows', () async {
      final (prompt, kept) = await _asked(
        SongAssist.variation,
        _about(_song(plain), level: SongLevel.medium),
        'FEEL rock\nCHORDS C\nRIFF\nE2:2 G2:2@h | A2:4',
      );
      expect(prompt, contains('Write a variation on this line.'));
      expect(prompt, contains('Medium level.'));
      expect(kept.song!.title, 'Made up, variation');

      // A vibrato is past Medium, so the same request refuses it.
      final (_, refused) = await _asked(
        SongAssist.variation,
        _about(_song(plain), level: SongLevel.medium),
        withAHammer,
      );
      expect(refused.song, isNull);
    });

    test('they have the limits Easier has', () {
      final long = _song([for (var bar = 0; bar < 33; bar++) 'E2:4'].join('|'));
      for (final assist in [SongAssist.harder, SongAssist.variation]) {
        expect(whyNot(assist, _about(_song(plain))), isNull);
        expect(
          whyNot(assist, _about(long)),
          'This song is longer than 32 bars.',
        );
      }
    });
  });

  group('A riff from the misses', () {
    const eightBars =
        'FEEL rock\nCHORDS E5\nRIFF\n'
        'E3:4 | F3:4 | E3:4 | F3:4 | E3:4 | F3:4 | E3:4 | F3:4';

    test('sends only the missed bars, and asks for eight at the same '
        'tempo', () async {
      final song = _song(_tenBars, tempoBpm: 90);
      final (prompt, checked) = await _asked(
        SongAssist.misses,
        _about(song, level: SongLevel.easy, missedBars: [2, 3, 7]),
        eightBars,
      );

      expect(prompt, contains('Write a guitar exercise of 8 bars'));
      expect(prompt, contains('Tempo 90. Easy level. 8 bars of 4 beats.'));
      expect(prompt, contains('The bars:\nE3:4 | F3:4 | C4:4\n'));
      // A bar that was played clean is not sent.
      expect(prompt, isNot(contains('G3:4')));

      final made = checked.song!;
      expect(made.title, 'Made up, misses');
      expect(made.bars, hasLength(8));
      expect(made.tempoBpm, 90);
      // It is a new piece, so the band is the one that came with it.
      expect(made.band!.chords, 'E5');
    });

    test('an exercise that is not eight bars is refused', () async {
      final (_, checked) = await _asked(
        SongAssist.misses,
        _about(_song(_tenBars), missedBars: [0]),
        'FEEL rock\nCHORDS E5\nRIFF\nE3:4 | F3:4',
      );
      expect(checked.song, isNull);
    });

    test('is not offered until a run has missed something', () {
      final song = _song(_tenBars);
      expect(
        whyNot(SongAssist.misses, _about(song)),
        'Play the song through first. This is written from the bars you '
        'miss.',
      );
      expect(whyNot(SongAssist.misses, _about(song, missedBars: [4])), isNull);
    });

    test('a run that missed everywhere sends its first sixteen bars', () {
      final song = _song([for (var bar = 0; bar < 20; bar++) 'F2:4'].join('|'));
      final prompt = missesPrompt(song, [
        for (var bar = 0; bar < 20; bar++) bar,
      ], SongLevel.easy);
      expect('F2:4'.allMatches(prompt), hasLength(16));
    });
  });

  group('A bass line under the chords', () {
    TabSong bassSong() {
      return _song(
        'E1:4 | A1:4 | E1:4',
        chords: 'Em | Am',
        instrument: Instrument.bass,
      );
    }

    test('sends the chart and not the line, and comes back the same '
        'length', () async {
      final (prompt, checked) = await _asked(
        SongAssist.bassLine,
        _about(bassSong(), level: SongLevel.easy),
        'FEEL rock\nCHORDS C\nRIFF\nE1:2 G1:2 | A1:2 C2:2 | E1:4',
      );

      expect(prompt, contains('Write a bass line to play under these chords'));
      expect(prompt, contains('4-string bass'));
      expect(prompt, contains('Tempo 100. Easy level. 3 bars of 4 beats.'));
      // The chart is two bars under three, so it is written out.
      expect(
        prompt,
        contains(
          'The band plays funk. Its chords, a bar at a time: Em | Am | Em\n',
        ),
      );
      // The line that is there already is not sent.
      expect(prompt, isNot(contains('E1:4')));

      final made = checked.song!;
      expect(made.title, 'Made up, bass line');
      expect(made.instrument, Instrument.bass);
      expect(made.bars, hasLength(3));
      expect(made.notes, hasLength(5));
      expect(made.band!.chords, 'Em | Am');
      expect(made.band!.feel, BandFeel.funk);
    });

    test('a line of another length is refused', () async {
      final (_, checked) = await _asked(
        SongAssist.bassLine,
        _about(bassSong()),
        'FEEL rock\nCHORDS C\nRIFF\nE1:4 | A1:4',
      );
      expect(checked.song, isNull);
    });

    test('is for a bass, and for a song with a chart', () {
      expect(whyNot(SongAssist.bassLine, _about(bassSong())), isNull);
      expect(
        whyNot(SongAssist.bassLine, _about(_song('E2:4'))),
        'This one is for a bass.',
      );
      final bass = bassSong();
      final noChart = TabSong(
        title: bass.title,
        tempoBpm: bass.tempoBpm,
        instrument: bass.instrument,
        notes: bass.notes,
        bars: bass.bars,
      );
      expect(
        whyNot(SongAssist.bassLine, _about(noChart)),
        'This song has no chord chart.',
      );
    });
  });

  group('new bars on the lane', () {
    test('a reply becomes lane pieces that fill its bars exactly', () {
      // It opens on a rest and ends on one, which a lane built by hand
      // never has to think about.
      final more = _song('-:1 E2:1 G2:2 | A2:2 -:2', tempoBpm: 120);
      final lane = toBarLine(
        laneFromSong(more)!,
        tempoBpm: 120,
        beatsPerBar: 4,
      );

      expect(lane.first, isA<LaneRest>());
      expect(lane.first.durationMs, 500);
      expect(lane.last, isA<LaneRest>());
      final steps = laneSteps(lane, tempoBpm: 120);
      expect(steps.last, 2 * 4 * laneStepsPerBeat);

      final back = songFromLane(lane, tempoBpm: 120);
      expect(back.bars, hasLength(2));
      // Each note is as far into the song as it was written.
      expect(
        [for (final note in back.notes) note.timeMs - back.bars.first.startMs],
        [for (final note in more.notes) note.timeMs],
      );
    });

    test('a lane that ends on a bar line is left as it is', () {
      final lane = [LaneNote(string: 6, fret: 0, durationMs: 2000)];
      expect(toBarLine(lane, tempoBpm: 120, beatsPerBar: 4), same(lane));
      final padded = toBarLine(lane, tempoBpm: 120, beatsPerBar: 3);
      expect(padded.last, isA<LaneRest>());
      // Four beats played in bars of three: two more reach the line.
      expect(padded.last.durationMs, 1000);
    });

    test('new bars start on a bar line, and the typed chords grow', () {
      final draft = LaneDraft(instrument: Instrument.guitar)
        ..tempoBpm = 120
        ..feel = BandFeel.rock
        ..typedChords = 'E5'
        // Six beats: one bar and half of the next.
        ..addNote(6, 0)
        ..setDuration(0, 3000);
      expect(draft.song.bars, hasLength(2));

      final more = _song('A2:4 | D3:4', chords: 'A5 | D5', tempoBpm: 120);
      draft.addBars(laneFromSong(more)!, chords: more.band!.chords);

      final song = draft.song;
      expect(song.bars, hasLength(4));
      // The first new note is on the third bar line, not six beats in.
      expect(song.notes[1].timeMs, song.bars[2].startMs);
      expect(song.notes[2].timeMs, song.bars[3].startMs);
      // 'E5' alone would have started over under the new bars.
      expect(draft.chords, 'E5 | E5 | A5 | D5');
      expect(song.band!.chords, 'E5 | E5 | A5 | D5');
    });
  });
}
