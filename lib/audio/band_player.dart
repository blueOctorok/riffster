import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../music/band.dart';
import '../music/practice_run.dart';
import 'wav.dart';

/// The band's recordings, in the order the audio thread knows them by.
/// A note is sent as a place in this list.
const _drums = ['kick', 'snare1', 'snare2', 'hat1', 'hat2'];

/// The pitches the bass and the guitar were recorded at, as MIDI
/// numbers. They are the numbers in the file names.
const _bassPitches = [28, 31, 34, 37, 39];
const _guitarPitches = [40, 45, 48, 51, 54, 57, 60, 63, 66, 69, 72, 75];

final _sampleNames = [
  ..._drums,
  for (final pitch in _bassPitches) 'bass$pitch',
  for (final pitch in _guitarPitches) 'guitar$pitch',
];

/// The count-in clicks come after the recordings.
final _clickSample = _sampleNames.length;
final _accentSample = _sampleNames.length + 1;

/// How loud each member sits in the mix, where 1 is a recording at its
/// full level. They are low on purpose. A kick, a bass note, and a chord
/// all land on beat one, and the guitar in your hands is on top of that,
/// and the speaker cannot go past full.
///
/// These were set by measuring, not by ear: every song was rendered
/// through the real mixer, and the levels moved until the loudest moment
/// of the loudest song stayed under 0.7 of full, with the bass a little
/// over the drums and the chords a little under them.
const _mixLevel = {
  BandVoice.kick: 0.46,
  BandVoice.snare: 0.36,
  BandVoice.hat: 0.15,
  BandVoice.bass: 0.22,
  // A strum is three or four of these at once.
  BandVoice.rhythm: 0.12,
  BandVoice.lead: 0.26,
};

/// How many numbers describe one note to the audio thread: its time,
/// which recording, how fast to play it, how loud, and when to let go.
/// windows/runner/guitar_monitor.cpp reads them in the same order.
const _noteNumbers = 5;

/// [notes] as the numbers the audio thread wants.
///
/// A pitched note names the nearest recording and a speed. Playing a
/// recording faster raises its pitch, and each semitone up is faster by
/// the twelfth root of two, the same ratio that sets the frets on a
/// neck. The recordings are three frets apart, so none is ever bent far
/// enough to sound like a different instrument.
Float64List bandNumbers(List<BandNote> notes) {
  final numbers = Float64List(notes.length * _noteNumbers);
  // The two snares and the two hi-hats take turns. The same recording
  // twice in a row is what makes a drum machine sound like one.
  var snares = 0;
  var hats = 0;
  for (var i = 0; i < notes.length; i++) {
    final note = notes[i];
    final (sample, rate) = switch (note.voice) {
      BandVoice.kick => (0, 1.0),
      BandVoice.snare => (1 + snares++ % 2, 1.0),
      BandVoice.hat => (3 + hats++ % 2, 1.0),
      BandVoice.bass => _recordingFor(
        note.midi,
        _bassPitches,
        first: _drums.length,
      ),
      BandVoice.rhythm || BandVoice.lead => _recordingFor(
        note.midi,
        _guitarPitches,
        first: _drums.length + _bassPitches.length,
      ),
    };
    final held = note.durationMs;
    numbers.setAll(i * _noteNumbers, [
      note.timeMs,
      sample.toDouble(),
      rate,
      note.strength * _mixLevel[note.voice]!,
      // Below zero means it is never let go, which is how a drum rings.
      held == null ? -1.0 : note.timeMs + held,
    ]);
  }
  return numbers;
}

/// The recording nearest [midi], and how fast to play it to reach
/// [midi]. [first] is where [pitches] start in the list of recordings.
(int sample, double rate) _recordingFor(
  int midi,
  List<int> pitches, {
  required int first,
}) {
  var nearest = 0;
  for (var i = 1; i < pitches.length; i++) {
    if ((pitches[i] - midi).abs() < (pitches[nearest] - midi).abs()) {
      nearest = i;
    }
  }
  final rate = math.pow(2, (midi - pitches[nearest]) / 12).toDouble();
  return (first + nearest, rate);
}

/// How messages reach the audio thread. A test passes its own.
typedef BandSend = Future<void> Function(String method, Object? arguments);

/// Plays the band on the audio thread, and keeps the stage in step
/// with it.
///
/// The band is started, stopped, slowed, and looped from here, by
/// copying what the run does. Its notes are timed by the audio thread,
/// which counts frames of sound, and not by the screen, which counts
/// frames of picture. Those are two clocks, and two clocks drift. So
/// once the band is playing, the stage follows the band: each frame it
/// asks how far apart the two are, and closes a tenth of the gap.
class BandPlayer {
  BandPlayer({BandSend? send, int Function()? nowMicros})
    : _send = send ?? _sendToAudioThread,
      _nowMicros = nowMicros ?? _appClock {
    if (send == null) _methods.setMethodCallHandler(_onCall);
  }

  static const _methods = MethodChannel('riffster/guitar');

  /// Past this, the stage and the band are not drifting. One of them
  /// was moved, or the cable was pulled.
  static const _lostMs = 80.0;

  /// Frames to wait before starting the band again where the stage is.
  /// Half a second, so one bad reading does not restart it.
  static const _lostFramesBeforeRestart = 30;

  /// A report older than this is from an audio thread that has stopped.
  static const _staleMs = 200.0;

  /// The share of the gap closed each frame, and the most song time one
  /// frame may be bent by. Small, so the notes never jump on screen.
  static const _pull = 0.1;
  static const _maxPullMs = 3.0;

  final BandSend _send;
  final int Function() _nowMicros;
  static final _watch = Stopwatch()..start();
  static int _appClock() => _watch.elapsedMicroseconds;

  var _samplesSent = false;
  List<BandNote> _notes = const [];

  /// The run the band is playing along with. Null while it is silent.
  PracticeRun? _following;

  /// Goes up with every start. A report carries the number of the start
  /// it belongs to, so one from before a restart is not believed.
  var _serial = 0;
  var _speed = 1.0;
  LoopRange? _loop;

  /// Where the run was after its last frame. Anything else that moves
  /// it is the player: Restart, the slider, a new loop.
  var _expectedMs = 0.0;
  ({int serial, double positionMs, int atMicros})? _report;
  var _lostFrames = 0;

  /// True while the band is playing. Its count-in clicks then come from
  /// the audio thread too, in time with it.
  bool get playing => _following != null;

  /// Reads the recordings and hands them to the audio thread. Once is
  /// enough: it keeps them when the cable is pulled and put back.
  Future<void> loadSamples() async {
    for (final (index, name) in _sampleNames.indexed) {
      final file = await rootBundle.load('assets/band/$name.wav');
      final wav = wavSound(file.buffer.asUint8List());
      await _send('bandSample', [index, wav.sampleRate, wav.pcm16]);
    }
    const rate = 48000;
    await _send('bandSample', [
      _clickSample,
      rate,
      clickPcm(sampleRate: rate, hertz: 1046.5),
    ]);
    await _send('bandSample', [
      _accentSample,
      rate,
      clickPcm(sampleRate: rate, hertz: 1568),
    ]);
    _samplesSent = true;
  }

  /// Makes the band do what [run] is doing. Call it whenever the run
  /// changes, and after every frame. [notes] is the band's part for the
  /// song on the stage, and empty when there should be no band.
  void mirror(PracticeRun run, List<BandNote> notes) {
    if (!identical(notes, _notes)) {
      _notes = notes;
      _tell('bandNotes', bandNumbers(notes));
    }
    if (!run.playing || notes.isEmpty || !_samplesSent) {
      if (playing) _stop();
      return;
    }
    final moved =
        !identical(run, _following) || (run.positionMs - _expectedMs).abs() > 1;
    if (moved) return _start(run);
    if (run.speed != _speed) {
      _speed = run.speed;
      _tell('bandSpeed', _speed);
    }
    if (run.loop != _loop) {
      _loop = run.loop;
      _tell('bandLoop', _loopNumbers);
    }
  }

  /// Tells the player the run's own clock has just moved it a frame.
  void stepped(PracticeRun run) => _expectedMs = run.positionMs;

  /// How much longer or shorter to call the coming frame, so that [run]
  /// ends it where the band is. [step] is the frame's real length.
  Duration nudge(PracticeRun run, Duration step) {
    final report = _report;
    if (!identical(run, _following) ||
        report == null ||
        report.serial != _serial) {
      return Duration.zero;
    }
    final agoMs = (_nowMicros() - report.atMicros) / 1000;
    if (agoMs > _staleMs) return Duration.zero;
    // Both sides are song time. The band has moved on since it sent the
    // report, and the run is about to move by this frame.
    final bandMs = report.positionMs + agoMs * _speed;
    final runMs = run.positionMs + step.inMicroseconds / 1000 * _speed;
    var aheadMs = bandMs - runMs;
    final loop = _loop;
    if (loop != null) {
      // At the loop's end one of the two wraps a moment before the
      // other, and they look a whole loop apart.
      if (aheadMs > loop.lengthMs / 2) aheadMs -= loop.lengthMs;
      if (aheadMs < -loop.lengthMs / 2) aheadMs += loop.lengthMs;
    }
    if (aheadMs.abs() > _lostMs) {
      if (++_lostFrames > _lostFramesBeforeRestart) _start(run);
      return Duration.zero;
    }
    _lostFrames = 0;
    final pullMs = (aheadMs * _pull).clamp(-_maxPullMs, _maxPullMs);
    // The pull is song time and the frame is real time.
    return Duration(microseconds: (pullMs / _speed * 1000).round());
  }

  /// The audio thread saying where the band was [ageMs] ago.
  void heard({
    required int serial,
    required double positionMs,
    required double ageMs,
  }) {
    _report = (
      serial: serial,
      positionMs: positionMs,
      atMicros: _nowMicros() - (ageMs * 1000).round(),
    );
  }

  void dispose() {
    if (playing) _stop();
    _methods.setMethodCallHandler(null);
  }

  void _start(PracticeRun run) {
    _following = run;
    _serial++;
    _speed = run.speed;
    _loop = run.loop;
    _expectedMs = run.positionMs;
    _report = null;
    _lostFrames = 0;
    final countIn = run.countIn;
    final beatMs = countIn == null
        ? 0.0
        : (countIn.endMs - countIn.startMs) / countIn.beats;
    _tell(
      'bandStart',
      Float64List.fromList([
        _serial.toDouble(),
        run.positionMs,
        // The band comes in when the count is over.
        countIn?.endMs ?? run.positionMs,
        _speed,
        ..._loopNumbers,
        if (countIn != null)
          for (var beat = 0; beat < countIn.beats; beat++) ...[
            countIn.startMs + beat * beatMs,
            (beat == 0 ? _accentSample : _clickSample).toDouble(),
            1,
            1,
            -1,
          ],
      ]),
    );
  }

  void _stop() {
    _following = null;
    _tell('bandStop');
  }

  /// Sends a message and does not wait for it. Nothing comes back, and
  /// the frame that sent it must not be held up.
  void _tell(String method, [Object? arguments]) {
    unawaited(_send(method, arguments));
  }

  /// The loop's two ends. Two zeros mean no loop.
  Float64List get _loopNumbers {
    final loop = _loop;
    return Float64List.fromList([
      loop?.startMs.toDouble() ?? 0,
      loop?.endMs.toDouble() ?? 0,
    ]);
  }

  Future<void> _onCall(MethodCall call) async {
    if (call.method != 'bandClock') return;
    final numbers = call.arguments;
    if (numbers is! Float64List || numbers.length != 3) return;
    heard(
      serial: numbers[0].round(),
      positionMs: numbers[1],
      ageMs: numbers[2],
    );
  }

  static Future<void> _sendToAudioThread(
    String method,
    Object? arguments,
  ) async {
    if (!Platform.isWindows) return;
    try {
      await _methods.invokeMethod<void>(method, arguments);
    } catch (_) {
      // No audio thread, or one that is shutting down. The stage runs
      // on its own clock without it.
    }
  }
}
