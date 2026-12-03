import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/audio/band_player.dart';
import 'package:riffster/audio/wav.dart';
import 'package:riffster/data/demo_song.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/music/band.dart';
import 'package:riffster/music/practice_run.dart';

/// A band player that writes down what it would have sent to the audio
/// thread, and reads the time from a clock the test moves by hand.
class _Booth {
  _Booth() {
    player = BandPlayer(
      send: (method, arguments) async => sent.add((method, arguments)),
      nowMicros: () => nowMicros,
    );
  }

  late final BandPlayer player;
  final sent = <(String, Object?)>[];
  var nowMicros = 0;

  List<String> get methods => [for (final (method, _) in sent) method];

  /// The numbers of the last message called [method].
  Float64List last(String method) {
    return sent.lastWhere((message) => message.$1 == method).$2 as Float64List;
  }
}

const _frame = Duration(milliseconds: 16);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final song = warmUpFor(Instrument.guitar);
  final notes = bandFor(song, seat: BandSeat.rhythm);

  /// A booth with its recordings loaded and nothing written down yet.
  Future<_Booth> ready() async {
    final booth = _Booth();
    await booth.player.loadSamples();
    booth.sent.clear();
    return booth;
  }

  /// One frame of the stage, the way the shell runs it.
  void frame(_Booth booth, PracticeRun run) {
    booth.nowMicros += _frame.inMicroseconds;
    run.advance(_frame + booth.player.nudge(run, _frame));
    booth.player.stepped(run);
    booth.player.mirror(run, notes);
  }

  test('every recording is on disk, as sound the audio thread can use', () {
    final files = Directory('assets/band')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.wav'))
        .toList();

    expect(files, hasLength(22));
    for (final file in files) {
      final sound = wavSound(file.readAsBytesSync());
      expect(sound.sampleRate, 44100, reason: file.path);
      expect(sound.pcm16, isNotEmpty, reason: file.path);
    }
  });

  test('a sound comes back out of a WAV the way it went in', () {
    final pcm = Uint8List.fromList([1, 2, 3, 4, 5, 6]);

    final sound = wavSound(wavBytes(pcm, sampleRate: 48000));

    expect(sound.sampleRate, 48000);
    expect(sound.pcm16, pcm);
    expect(() => wavSound(Uint8List(12)), throwsFormatException);
  });

  test('loading sends all 22 recordings and the two count-in clicks', () async {
    final booth = _Booth();

    await booth.player.loadSamples();

    expect(booth.methods, List.filled(24, 'bandSample'));
    final places = [for (final (_, sample) in booth.sent) (sample as List)[0]];
    expect(places, [for (var place = 0; place < 24; place++) place]);
  });

  test('a note is sent as a recording, a speed, a level, and an end', () {
    final numbers = bandNumbers(const [
      BandNote(timeMs: 0, voice: BandVoice.snare, strength: 1),
      BandNote(timeMs: 500, voice: BandVoice.snare, strength: 1),
      // The lowest bass recording is this very note.
      BandNote(
        timeMs: 0,
        voice: BandVoice.bass,
        strength: 1,
        midi: 28,
        durationMs: 400,
      ),
      // One fret above the guitar's lowest recording.
      BandNote(
        timeMs: 250,
        voice: BandVoice.lead,
        strength: 0.5,
        midi: 41,
        durationMs: 100,
      ),
    ]);

    // The two snares take turns, and a drum is never let go.
    expect(numbers.sublist(0, 3), [0, 1, 1]);
    expect(numbers.sublist(5, 8), [500, 2, 1]);
    expect(numbers[4], -1);
    // A recording at its own pitch plays at its own speed.
    expect(numbers.sublist(10, 13), [0, 5, 1]);
    expect(numbers[14], 400);
    // One fret up is faster by the twelfth root of two.
    expect(numbers[16], 10);
    expect(numbers[17], closeTo(1.0595, 0.0001));
    expect(numbers[19], 350);
    // Half as hard is half as loud as that voice's full level.
    final full = bandNumbers(const [
      BandNote(timeMs: 0, voice: BandVoice.lead, strength: 1, midi: 41),
    ])[3];
    expect(numbers[18], closeTo(full / 2, 1e-9));
  });

  test(
    'the band starts with the run, counts it in, and stops with it',
    () async {
      final booth = await ready();
      final run = PracticeRun(song);

      booth.player.mirror(run, notes);
      expect(booth.methods, ['bandNotes']);
      expect(booth.player.playing, isFalse);

      run.play();
      booth.player.mirror(run, notes);

      expect(booth.player.playing, isTrue);
      final start = booth.last('bandStart');
      final countIn = run.countIn!;
      expect(start[1], run.positionMs);
      // Silent until the count is over.
      expect(start[2], countIn.endMs);
      expect(start[3], 1);
      // Four clicks a beat apart, the first one the high one.
      final clicks = [for (var at = 6; at < start.length; at += 5) start[at]];
      final beatMs = (countIn.endMs - countIn.startMs) / CountIn.beats;
      expect(clicks, [
        for (var beat = 0; beat < 4; beat++) countIn.startMs + beat * beatMs,
      ]);
      expect(start[7], 23);
      expect(start[12], 22);

      run.pause();
      booth.player.mirror(run, notes);
      expect(booth.methods.last, 'bandStop');
      expect(booth.player.playing, isFalse);
    },
  );

  test('the band waits for its recordings, and for a part to play', () async {
    final booth = _Booth();
    final run = PracticeRun(song)..play();

    booth.player.mirror(run, notes);
    expect(booth.player.playing, isFalse);

    await booth.player.loadSamples();
    booth.player.mirror(run, const []);
    expect(booth.player.playing, isFalse);

    booth.player.mirror(run, notes);
    expect(booth.player.playing, isTrue);

    // The band is switched off in the middle of the song.
    booth.player.mirror(run, const []);
    expect(booth.player.playing, isFalse);
  });

  test(
    'frames alone do not restart it, and a move by the player does',
    () async {
      final booth = await ready();
      final run = PracticeRun(song)..play();
      booth.player.mirror(run, notes);

      for (var i = 0; i < 20; i++) {
        frame(booth, run);
      }
      expect(
        booth.methods.where((method) => method == 'bandStart'),
        hasLength(1),
      );

      run.seek(run.positionMs + 700);
      booth.player.mirror(run, notes);

      expect(
        booth.methods.where((method) => method == 'bandStart'),
        hasLength(2),
      );
      expect(booth.last('bandStart')[0], 2);
      expect(booth.last('bandStart')[1], run.positionMs);
    },
  );

  test('a new speed and a new loop are passed on without a restart', () async {
    final booth = await ready();
    final run = PracticeRun(song)..play();
    booth.player.mirror(run, notes);
    frame(booth, run);
    booth.sent.clear();

    run.speed = 0.7;
    booth.player.mirror(run, notes);
    expect(booth.sent.single, ('bandSpeed', 0.7));
  });

  test('the stage is pulled toward the band a little each frame', () async {
    final booth = await ready();
    final run = PracticeRun(song)..play();
    booth.player.mirror(run, notes);

    // No word from the band yet, so the frame is left alone.
    expect(booth.player.nudge(run, _frame), Duration.zero);

    // The band says it is 20 ms past where the stage will be.
    booth.player.heard(
      serial: 1,
      positionMs: run.positionMs + _frame.inMilliseconds + 20,
      ageMs: 0,
    );
    final pull = booth.player.nudge(run, _frame);
    // A tenth of the gap: enough to close it in a moment, and too
    // little for the eye to see the notes speed up.
    expect(pull, const Duration(milliseconds: 2));

    // The same gap the other way holds the stage back.
    booth.player.heard(
      serial: 1,
      positionMs: run.positionMs + _frame.inMilliseconds - 20,
      ageMs: 0,
    );
    expect(booth.player.nudge(run, _frame), const Duration(milliseconds: -2));

    // A report from before the last restart is about a different start.
    booth.player.heard(serial: 0, positionMs: 9000, ageMs: 0);
    expect(booth.player.nudge(run, _frame), Duration.zero);
  });

  test('a stage that follows the band ends up where the band is', () async {
    final booth = await ready();
    final run = PracticeRun(song)..play();
    booth.player.mirror(run, notes);
    // The band's clock runs a hair fast and started 30 ms ahead.
    var bandMs = run.positionMs + 30;

    for (var i = 0; i < 120; i++) {
      booth.player.heard(serial: 1, positionMs: bandMs, ageMs: 0);
      // The band keeps playing while the frame is drawn.
      frame(booth, run);
      bandMs += _frame.inMilliseconds * 1.001;
    }

    expect(run.positionMs, closeTo(bandMs, 1));
    expect(
      booth.methods.where((method) => method == 'bandStart'),
      hasLength(1),
    );
  });

  test('a band that has lost the stage is started again, once', () async {
    final booth = await ready();
    final run = PracticeRun(song)..play();
    booth.player.mirror(run, notes);

    for (var i = 0; i < 40; i++) {
      // Half a second away, every frame: something stalled.
      booth.player.heard(serial: 1, positionMs: run.positionMs + 500, ageMs: 0);
      frame(booth, run);
    }

    expect(
      booth.methods.where((method) => method == 'bandStart'),
      hasLength(2),
    );
    // Once. After that the old band's reports are no longer believed.
    expect(booth.last('bandStart')[0], 2);
  });

  test('an old report is not believed', () async {
    final booth = await ready();
    final run = PracticeRun(song)..play();
    booth.player.mirror(run, notes);

    booth.player.heard(serial: 1, positionMs: run.positionMs + 40, ageMs: 0);
    booth.nowMicros += 300000;

    expect(booth.player.nudge(run, _frame), Duration.zero);
  });
}
