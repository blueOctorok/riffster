import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../account/account.dart';
import '../account/song_sync.dart';
import '../create/riffster_create.dart';
import '../audio/band_player.dart';
import '../audio/clip_recorder.dart';
import '../audio/guitar_ear.dart';
import '../audio/pitch.dart';
import '../data/demo_song.dart';
import '../data/library_item.dart';
import '../data/library_store.dart';
import '../data/settings_store.dart';
import '../import/guitar_pro_reader.dart';
import '../import/open_tab_file.dart';
import '../models/band_chart.dart';
import '../models/fretting_finger.dart';
import '../models/instrument.dart';
import '../models/tab_song.dart';
import '../music/band.dart';
import '../music/chord_course.dart';
import '../music/chord_lane.dart';
import '../music/create_riff.dart';
import '../music/drill_line.dart';
import '../music/find_note.dart';
import '../music/instrument_rule.dart';
import '../music/lane_draft.dart';
import '../music/scale_line.dart';
import '../music/song_assist.dart';
import '../music/song_by_name.dart';
import '../music/song_level.dart';
import '../music/technique_line.dart';
import '../music/practice_run.dart';
import '../theme/neck_theme.dart';
import '../theme/riffster_theme.dart';
import '../widgets/build/build_panel.dart';
import '../widgets/account_dialog.dart';
import '../widgets/create/assist_button.dart';
import '../widgets/create/create_form.dart';
import '../widgets/open_menu.dart';
import '../widgets/paste_tab_dialog.dart';
import '../widgets/segment_switch.dart';
import '../widgets/finger_colors.dart';
import '../widgets/practice/band_controls.dart';
import '../widgets/practice/chord_choices.dart';
import '../widgets/practice/drill_choices.dart';
import '../widgets/practice/find_note_view.dart';
import '../widgets/practice/line_choices.dart';
import '../widgets/practice/technique_choices.dart';
import '../widgets/practice/feedback_strip.dart';
import '../widgets/practice/run_summary_card.dart';
import '../widgets/practice/timing_check_dialog.dart';
import '../widgets/practice/transport_dock.dart';
import '../widgets/room.dart';
import '../widgets/shell/app_area.dart';
import '../widgets/shell/input_panel.dart';
import '../widgets/shell/input_status.dart';
import '../widgets/shell/side_rail.dart';
import '../widgets/stage/stage_view.dart';
import 'home_area.dart';
import 'library_area.dart';

/// The frame around every area of the app: the rail down the left, the
/// area you are in beside it, and the input panel that slides over it.
///
/// The shell owns the things with a lifetime: the three runs, the frame
/// timer, the audio input, and the band. They outlive any one area, so a song
/// keeps its place while you look at Home, and the input stays open
/// wherever you are. The shell hands them to widgets that listen for
/// themselves, so a frame of animation or a jump of the level meter
/// never rebuilds the whole window.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.store,
    required this.library,
    required this.account,
    required this.sync,
    required this.create,
  });

  final SettingsStore store;
  final LibraryStore library;
  final Account account;

  /// Keeps [library] and [account]'s copy of the songs in step.
  final SongSync sync;

  /// Create's line to the AI.
  final CreateService create;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  final _reader = GuitarProReader();
  final _ear = GuitarEar();
  final _band = BandPlayer();
  late final Ticker _ticker;

  /// True while the frame timer is moving the run. A run tells its
  /// listeners about changes it makes to itself in the middle of a
  /// frame, such as wrapping a loop. The band is brought up to date once
  /// the frame is over, and not halfway through it.
  var _ticking = false;

  /// The band's part, and the song and seat it was worked out for, so
  /// it is worked out once a song and not once a frame.
  TabSong? _bandSong;
  BandSeat? _bandSeat;
  List<BandNote> _bandNotes = const [];

  /// The song, the chord lane, and the practice line each keep their
  /// own run. Leaving one and coming back finds its place, its marks,
  /// and its loop exactly as they were.
  late final PracticeRun _songRun;

  /// The song as it was loaded, which is the hard version. Easy and
  /// medium are worked out from this, so a level change can come back.
  late TabSong _hardSong;
  var _songLevel = SongLevel.hard;

  /// The song being put together in Build, and the run that plays it.
  late final LaneDraft _draft;
  late final PracticeRun _laneRun;

  /// The built song as it was last kept, so Save can say "Saved" until
  /// the lane changes again.
  TabSong? _savedLane;
  late final PracticeRun _practiceRun;

  /// The root and the shape of the line on the Practice stage. E major
  /// until the player picks something else. Both instruments have an E.
  var _pitchClass = 4;
  var _lineKind = LineKind.major;
  var _practicePage = PracticePage.scales;

  /// Which step of the chord course the Chords page is on.
  var _chordStep = 0;
  late final FindNote _find;
  var _drillKind = DrillKind.fingerWarmup;
  var _drillBars = DrillBars.four;
  var _noteValue = NoteValue.eighth;
  var _drillLevel = DrillLevel.easy;
  var _techniqueLevel = DrillLevel.easy;
  final _techniqueKinds = <TechniqueKind>{TechniqueKind.hammerOn};

  /// The ticker reports time since it started. The run wants the time
  /// since the last frame, so the last reading is kept to subtract.
  var _lastTick = Duration.zero;

  /// Time since the run's clock last moved. A pluck lands between two
  /// frames, and the run only knows the time of the last one.
  final _sinceFrame = Stopwatch();

  /// The count-in beat that last clicked, so each beat clicks once.
  int? _countBeat;

  /// Whether the song had reached its end the last time it was looked
  /// at, so its score is kept once and not on every change after.
  var _songWasFinished = false;

  /// Null outside a debug build.
  final _clips = ClipRecorder.forThisBuild();

  var _area = AppArea.home;
  var _inputOpen = false;
  var _opening = false;

  /// True while the AI is writing. One request goes out at a time.
  var _aiBusy = false;

  /// Why the last request to the AI came back with nothing.
  String? _aiMessage;

  /// The bars the song's loop covers, counted from zero. A null end
  /// means the last bar, whatever song is loaded.
  var _loopFromBar = 0;
  int? _loopToBar;

  Timer? _guitarWatch;
  HeardInput? _input;
  var _looking = false;
  var _earFailed = false;

  /// True while the open input is sending no sound at all.
  var _inputSilent = false;
  var _speakerOn = false;

  /// Full is the monitor level that sounded right. Lower turns only the
  /// speaker copy down. The pitch copy stays at the raw cable level.
  var _volume = 1.0;
  final _level = ValueNotifier(0.0);

  /// The pitch that is ringing, for the tuner. Null when nothing is.
  final _tone = ValueNotifier<double?>(null);

  /// Build plays the lane. Practice plays the scale or arpeggio.
  /// Everything else plays the song.
  bool get _building => _area == AppArea.build;
  bool get _practicing => _area == AppArea.practice;
  PracticeRun get _run => switch (_area) {
    AppArea.build => _laneRun,
    AppArea.practice => _practiceRun,
    _ => _songRun,
  };
  SettingsStore get _store => widget.store;
  LibraryStore get _library => widget.library;

  /// Find the note has no scrolling song, so the play keys stay quiet.
  bool get _finding => _practicing && _practicePage == PracticePage.find;

  /// Only Songs, Build, and a scrolling Practice page have a stage.
  /// Nothing can be played or looped anywhere else.
  bool get _onStage =>
      !_finding &&
      (_area == AppArea.songs ||
          _area == AppArea.build ||
          _area == AppArea.practice);

  bool get _canPlay {
    return _onStage && !_opening && _run.timeline.moments.isNotEmpty;
  }

  InputStatus get _inputStatus {
    return InputStatus(
      input: _input,
      failed: _earFailed,
      silent: _inputSilent,
      looking: _looking,
    );
  }

  @override
  void initState() {
    super.initState();
    final instrument = _store.instrument ?? offeredInstruments.first;
    _hardSong = warmUpFor(instrument);
    _songRun = PracticeRun(_hardSong);
    _draft = LaneDraft(instrument: instrument)..addListener(_onLane);
    _laneRun = PracticeRun(_draft.song);
    _practiceRun = PracticeRun(_practiceSong(instrument));
    _find = FindNote(instrument: instrument);
    _ticker = createTicker(_onTick);
    _songRun.addListener(_syncTicker);
    _songRun.addListener(_keepBestScore);
    _laneRun.addListener(_syncTicker);
    _practiceRun.addListener(_syncTicker);
    for (final run in [_songRun, _laneRun, _practiceRun]) {
      run.addListener(_syncBand);
    }
    widget.account.addListener(_onAccount);
    widget.create.addListener(_onGenerationsLeft);
    // Whoever was signed in last time is signed in already, so their
    // songs are fetched as the app opens, and so is what they have
    // left to spend in Create.
    unawaited(_syncSongs());
    unawaited(widget.create.refreshLeft());
    // Widget tests must not open the microphone or the speaker.
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    // A recording that will not load leaves the band silent. The stage
    // still works.
    _band.loadSamples().then((_) => _syncBand(), onError: (Object _) {});
    _ear.instrument = _run.song.instrument;
    _ear.onPluck = _onPluck;
    _ear.onSound = _clips?.add;
    _ear.onLevel = (level) => _level.value = level;
    _ear.onTone = (hertz) {
      _tone.value = hertz;
      if (hertz != null) _run.hearPitch(hertz);
    };
    _ear.onReady = _onReady;
    _ear.onSilent = (silent) {
      if (mounted) setState(() => _inputSilent = silent);
    };
    _ear.start().catchError((Object _) {
      if (mounted) setState(() => _earFailed = true);
    });
    // A cable plugged in after the window opens is invisible until we ask
    // Windows again. The first list is taken at startup.
    _guitarWatch = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || _looking) return;
      _ear.lookForGuitar();
    });
  }

  /// Someone signed in or out. The rail shows who, and a login brings
  /// its songs with it.
  void _onAccount() {
    if (!mounted) return;
    setState(() {});
    unawaited(_syncSongs());
    unawaited(widget.create.refreshLeft());
  }

  /// Create shows how many generations are left.
  void _onGenerationsLeft() {
    if (mounted) setState(() {});
  }

  /// Why the AI cannot be asked right now, or null when it can.
  String? get _aiBlocked {
    if (widget.account.email == null) return 'Sign in to use this.';
    if (_aiBusy) return 'The AI is writing.';
    return null;
  }

  /// Asks the AI for something and hands [then] the song it wrote. A
  /// refusal is kept in words, for Create to show. Build has no line
  /// for it, so there it comes up from the bottom.
  Future<void> _askAi(
    Future<CheckedRiff> Function() ask,
    void Function(TabSong song) then,
  ) async {
    if (_aiBlocked != null) return;
    setState(() {
      _aiBusy = true;
      _aiMessage = null;
    });
    String? problem;
    try {
      final checked = await ask();
      if (!mounted) return;
      final song = checked.song;
      if (song != null) then(song);
      problem = checked.problem;
    } on CreateFailure catch (error) {
      problem = error.message;
    } finally {
      if (mounted) {
        setState(() {
          _aiBusy = false;
          _aiMessage = problem;
        });
        if (problem != null && _building) _say(problem);
      }
    }
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Puts a song the AI wrote on the stage and in the Library, under a
  /// name no other song has, so it replaces nothing.
  void _openCreated(TabSong created) {
    final song = _library.withFreeTitle(created);
    if (!_openSong(song)) return;
    _keep(song);
    _go(AppArea.songs);
  }

  /// What the AI can do with the lane, as buttons beside Save.
  static const _laneAssists = [SongAssist.more, SongAssist.easier];

  /// Continue grows the lane. Anything else leaves the lane as it is
  /// and opens what came back as a song of its own.
  Future<void> _assistLane(SongAssist assist) {
    if (assist == SongAssist.more) return _continueLane();
    final ask = _laneAsk;
    return _askAi(
      () => askForAssist(send: widget.create.send, assist: assist, ask: ask),
      _openCreated,
    );
  }

  /// The lane, as something to ask the AI about.
  AssistAsk get _laneAsk {
    final lane = _draft.song;
    return AssistAsk(
      // A lane with no name is titled by its notes, such as
      // "6:3 · 6:5", which is no name to build another on.
      song: _draft.name.trim().isEmpty ? lane.withTitle('Untitled') : lane,
      // Build has every technique, so the AI may use any.
      level: SongLevel.hard,
      bars: 4,
    );
  }

  /// Asks for four more bars and puts them on the end of the lane.
  Future<void> _continueLane() {
    final ask = _laneAsk;
    final asked = ask.song;
    return _askAi(
      () => askForMoreBars(
        send: widget.create.send,
        song: asked,
        bars: ask.bars,
        level: ask.level,
      ),
      (more) {
        final lane = laneFromSong(more);
        final chords = more.band?.chords;
        // The reply was written for the lane as it was when it was
        // asked for. On another instrument or at another tempo its
        // notes would land in the wrong place.
        final stillFits =
            _draft.instrument == asked.instrument &&
            _draft.tempoBpm == asked.tempoBpm &&
            whyNot(SongAssist.more, _laneAsk) == null;
        if (lane == null || chords == null || !stillFits) {
          _say('The lane changed while the AI was writing. Nothing was added.');
          return;
        }
        _draft.addBars(lane, chords: chords);
      },
    );
  }

  /// Sends the account what it has not seen and fetches what this
  /// machine lacks. Nothing waits on it. When a song arrives, the
  /// Library is drawn again with it in.
  Future<void> _syncSongs() async {
    final arrived = await widget.sync.run();
    if (arrived && mounted) setState(() {});
  }

  /// Keeps [song] in the Library, and with the account when someone is
  /// signed in.
  void _keep(TabSong song) {
    unawaited(_library.save(song));
    unawaited(_syncSongs());
  }

  /// Takes [item] out of the Library. Signed in, it leaves the account
  /// too. Signed out, the account is not told, and the song comes back
  /// with the next sign-in.
  void _remove(LibraryItem item) {
    final signedOut = widget.account.email == null;
    setState(() {
      unawaited(_library.remove(item, keepOnAccount: signedOut));
    });
    unawaited(_syncSongs());
  }

  @override
  void dispose() {
    widget.account.removeListener(_onAccount);
    widget.create.removeListener(_onGenerationsLeft);
    _store.flush();
    _guitarWatch?.cancel();
    _ticker.dispose();
    _songRun.dispose();
    _laneRun.dispose();
    _draft.dispose();
    _practiceRun.dispose();
    _find.dispose();
    _level.dispose();
    _tone.dispose();
    _reader.dispose();
    _band.dispose();
    _ear.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final step = elapsed - _lastTick;
    _lastTick = elapsed;
    _sinceFrame
      ..reset()
      ..start();
    final run = _run;
    // While the band plays, the frame is stretched or squeezed a hair
    // so the stage stays on the band's clock.
    final bent = step + _band.nudge(run, step);
    _ticking = true;
    run.advance(bent.isNegative ? Duration.zero : bent);
    _ticking = false;
    _band.stepped(run);
    _syncBand();
    // The band clicks its own count-in, in time with its first note.
    if (!_band.playing) _clickOnCountBeat();
    // A stalled frame, or the machine waking, is not practice.
    if (_run.playing) {
      final played = step > const Duration(seconds: 1)
          ? const Duration(seconds: 1)
          : step;
      _store.addPractice(played);
    }
  }

  /// The frame timer runs only while something is moving. A still
  /// stage costs nothing, which matters on a laptop battery.
  void _syncTicker() {
    final wanted = _run.needsFrames;
    if (wanted == _ticker.isActive) return;
    if (wanted) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  /// Makes the band do what the run on the stage is doing.
  void _syncBand() {
    if (_ticking) return;
    _band.mirror(_run, _bandPart());
  }

  /// The band's part for the song on the stage. Empty when the band is
  /// switched off, the song has none, or the input cannot carry it.
  List<BandNote> _bandPart() {
    if (!_store.bandOn || _bandSilentBecause != null) return const [];
    final song = _run.song;
    final seat = _store.seat;
    if (!identical(song, _bandSong) || seat != _bandSeat) {
      _bandSong = song;
      _bandSeat = seat;
      _bandNotes = bandFor(song, seat: seat);
    }
    return _bandNotes;
  }

  /// Why the band cannot be heard, or null when it can.
  ///
  /// The band is mixed on the audio thread that owns the speakers, and
  /// that thread only runs while a guitar cable is open on its own. The
  /// room mic is the one input that must never get a band: the mic
  /// would hear the speakers, and the notes would be scored against it.
  String? get _bandSilentBecause {
    final input = _input;
    if (input != null && input.exclusive) return null;
    if (input?.active == EarSource.mic) return 'Quiet on the room mic';
    if (input?.isGuitar ?? false) return 'Not on this input yet';
    return 'Plug in to hear it';
  }

  /// Gives the Library the score of a song that has just been played
  /// from its first note to its last. A run started partway through has
  /// notes with no mark, so it says nothing about the whole song.
  void _keepBestScore() {
    final finished = _songRun.finished;
    if (finished && !_songWasFinished && _songRun.judgedWholeSong) {
      // Not waited on: the score counts from now, and the write to
      // disk can finish when it finishes.
      unawaited(
        _library.recordRun(
          libraryIdOf(_songRun.song),
          speed: _songRun.scoredSpeed,
          accuracy: _songRun.summary.accuracy,
          level: _songLevel,
        ),
      );
    }
    _songWasFinished = finished;
  }

  /// The delay the timing check found on the open input, if it has
  /// been run there.
  double? get _measuredDelayMs {
    final route = _input?.route;
    return route == null ? null : _store.inputDelayMs(route);
  }

  void _onPluck(int? midi, double agoMs, {bool picked = true}) {
    if (!mounted) return;
    if (_finding) {
      _find.play(midi);
      return;
    }
    // Three delays, all in real milliseconds. The cable and Windows
    // hold the sound for a while: measured by the timing check, or
    // else guessed. The detector then took [agoMs] to name the note.
    // Against those, the run's clock stopped at the last frame, so
    // that much of the delay has not happened yet as far as the run
    // knows.
    final cableMs =
        _measuredDelayMs ?? _input?.latencyMs.toDouble() ?? inputLatencyMs;
    final sinceFrameMs = _sinceFrame.elapsedMicroseconds / 1000;
    _run.pluck(midi, latencyMs: cableMs + agoMs - sinceFrameMs, picked: picked);
  }

  /// Ticks once on each beat of the count-in, higher on the first.
  void _clickOnCountBeat() {
    // Null whenever nothing is being counted, so a count that starts
    // over clicks its first beat again.
    final countIn = _run.countIn;
    final beat = countIn?.beatAt(_run.positionMs).floor();
    final counted = beat != null && beat >= 0 && beat < countIn!.beats;
    if (counted && beat != _countBeat) _ear.click(accent: beat == 0);
    _countBeat = beat;
  }

  Future<void> _checkTiming() async {
    final route = _input?.route;
    if (route == null) return;
    _run.pause();
    final delayMs = await showTimingCheck(context, _ear);
    if (delayMs == null || !mounted) return;
    setState(() => _store.setInputDelayMs(route, delayMs));
  }

  /// Starts a clip, or saves the one being recorded with the notes on
  /// the stage as its answer.
  Future<void> _toggleClip() async {
    final clips = _clips!;
    if (!clips.recording) {
      setState(clips.start);
      return;
    }
    final song = _run.song;
    final stamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final path = await clips.save(
      name: '${song.instrument.name}-$stamp',
      sampleRate: _ear.sampleRate,
      notes: [
        for (final moment in _run.timeline.moments)
          // A chord has no one pitch to check, so it is a wildcard.
          moment.notes.length == 1 ? pitchName(moment.notes.first.midi) : '?',
      ],
    );
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved $path with the notes beside it.')),
    );
  }

  void _onReady(HeardInput status) {
    if (!mounted) return;
    setState(() {
      _input = status;
      _speakerOn = status.isGuitar && status.speakerReady;
    });
    _syncBand();
  }

  /// Runs something that closes and reopens the input, and shows
  /// "Looking…" while it does.
  Future<void> _reopenInput(Future<void> Function() reopen) async {
    if (_looking) return;
    setState(() {
      _looking = true;
      _earFailed = false;
    });
    try {
      await reopen();
    } catch (_) {
      if (mounted) setState(() => _earFailed = true);
    } finally {
      if (mounted) setState(() => _looking = false);
    }
  }

  /// Moves to [area]. Whatever was playing is paused where it stands,
  /// and is still there when you come back.
  void _go(AppArea area) {
    if (area == _area) return;
    _run.pause();
    setState(() {
      _area = area;
      _inputOpen = false;
    });
    // [_run] is now the run of the new area.
    _syncTicker();
    _ear.instrument = _run.song.instrument;
  }

  /// The line the Practice stage is showing: a scale, a chord, a
  /// drill, or a technique.
  TabSong _practiceSong(Instrument instrument) {
    return switch (_practicePage) {
      // Guitar grips. The page is not offered on a bass.
      PracticePage.chords => chordCourse[_chordStep],
      PracticePage.drills => practiceDrill(
        instrument: instrument,
        pitchClass: _pitchClass,
        kind: _drillKind,
        bars: _drillBars,
        value: _noteValue,
        level: _drillLevel,
      ),
      PracticePage.techniques => techniqueLine(
        instrument: instrument,
        kinds: _techniqueKinds,
        level: _techniqueLevel,
      ),
      PracticePage.scales || PracticePage.find => practiceLine(
        instrument: instrument,
        kind: _lineKind,
      ),
    };
  }

  /// Puts the current root and shape on the Practice stage, for the
  /// instrument the song is already using.
  void _loadPractice() {
    _practiceRun.load(_practiceSong(_songRun.song.instrument));
    _syncTicker();
    _ear.instrument = _run.song.instrument;
  }

  void _chooseLine({int? pitchClass, LineKind? kind}) {
    setState(() {
      if (pitchClass != null) _pitchClass = pitchClass;
      if (kind != null) _lineKind = kind;
    });
    _loadPractice();
  }

  /// Puts [song] on the stage. It does not change which area is open.
  void _loadSong(TabSong song) {
    _hardSong = song;
    _songRun.load(song);
    setState(() {
      _songLevel = SongLevel.hard;
      _loopFromBar = 0;
      _loopToBar = null;
    });
    _syncTicker();
    _ear.instrument = _run.song.instrument;
  }

  /// True when [song] is for the instrument in hand. When it is not, a
  /// line says which instrument it is for.
  ///
  /// Each door a song comes through already sorts by instrument. This
  /// is the one place all of them pass, so the rule is kept here too.
  bool _isForThisInstrument(TabSong song) {
    final problem = notForThisInstrument(
      song,
      playing: _songRun.song.instrument,
    );
    if (problem == null) return true;
    _say(problem);
    return false;
  }

  /// Puts a song that came from outside the stage on it: a file, a
  /// pasted tab, the Library, Create. False when it is for the other
  /// instrument, and then nothing changes.
  bool _openSong(TabSong song) {
    if (!_isForThisInstrument(song)) return false;
    _loadSong(song);
    return true;
  }

  /// Asks for a tab file: Guitar Pro, MusicXML, or a tab saved as text.
  Future<void> _open() {
    return _openFrom(
      () => openTabFile(context, _reader, playing: _songRun.song.instrument),
    );
  }

  /// Asks for a tab typed or pasted as text.
  Future<void> _pasteTab() {
    return _openFrom(
      () => showPasteTab(context, playing: _songRun.song.instrument),
    );
  }

  /// Puts the song [ask] comes back with on the stage and in the
  /// Library. Null from [ask] is a closed dialog, and nothing changes.
  Future<void> _openFrom(Future<TabSong?> Function() ask) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final song = await ask();
      if (mounted && song != null && _openSong(song)) {
        // Kept from here on, so it opens again without the file.
        _keep(song);
        _go(AppArea.songs);
      }
    } catch (error) {
      if (!mounted) return;
      _say(switch (error) {
        FormatException(:final message) => message,
        StateError(:final message) => message,
        _ => 'Could not read that file.',
      });
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _chooseInstrument(Instrument instrument) {
    _store.instrument = instrument;
    _loadSong(warmUpFor(instrument));
    // A page this instrument does not have, which is Chords on a bass.
    if (!PracticePage.pagesFor(instrument).contains(_practicePage)) {
      _practicePage = PracticePage.scales;
    }
    _loadPractice();
    _find.setInstrument(instrument);
    // A lane is strings and frets, so it cannot follow the player to
    // the other instrument.
    _draft.startOver(instrument);
  }

  /// Loops from the first missed bar through the last, at 70 percent.
  /// The run speeds itself up after clean passes.
  void _troubleSpots() {
    final bars = _run.missedBars();
    if (bars.isEmpty || !_onStage) return;
    setState(() {
      _loopFromBar = bars.first;
      _loopToBar = bars.last;
    });
    _run.workOnBars(fromBar: bars.first, toBar: bars.last);
  }

  void _toggleLoop() {
    if (_canPlay) _run.loop = _run.loop == null ? _loopRange() : null;
  }

  void _setLoopBars(int fromBar, int toBar) {
    setState(() {
      _loopFromBar = fromBar;
      _loopToBar = toBar;
    });
    _run.loop = _loopRange();
  }

  /// The stretch that repeats. A song with bar lines loops whole bars,
  /// so every pass stays in time. A song with none loops from its start
  /// to its end.
  ///
  /// The chosen bars are kept in range here. They are remembered across
  /// Songs, Build, and Practice, and a lane that has just lost its last
  /// bar is shorter than the loop that was set on it.
  LoopRange? _loopRange() {
    final song = _run.song;
    if (song.lengthMs <= 0) return null;
    final bars = song.bars;
    if (bars.isEmpty) return LoopRange(0, song.lengthMs);
    final last = bars.length - 1;
    final to = (_loopToBar ?? last).clamp(0, last);
    return LoopRange(bars[_loopFromBar.clamp(0, to)].startMs, bars[to].endMs);
  }

  /// Something in Build changed. When it was the music, the lane's song
  /// has been built again and goes on the stage. The playhead stays
  /// where it is unless the draft says otherwise, so a chord can be
  /// dropped mid-loop.
  void _onLane() {
    if (!identical(_draft.song, _laneRun.song)) {
      final wasLooping = _laneRun.loop != null;
      _laneRun.load(_draft.song, keepPlace: _draft.keepsPlace);
      // Loading clears the loop, and the lane's length has changed anyway.
      if (wasLooping) _laneRun.loop = _loopRange();
      _syncTicker();
      _ear.instrument = _run.song.instrument;
    }
    setState(() {});
  }

  /// Keeps the built song in the Library under the name it was given.
  /// Saving again under the same name replaces it.
  void _saveLane() {
    final song = _draft.song;
    _keep(song);
    setState(() => _savedLane = song);
  }

  /// Opens one of the player's own songs in Build. [lane] is the song
  /// as lane pieces.
  void _editInBuild(TabSong song, List<LanePiece> lane) {
    if (!_isForThisInstrument(song)) return;
    _draft.open(song, lane);
    // It is in the Library exactly as it stands.
    _savedLane = _draft.song;
    _go(AppArea.build);
  }

  void _chooseSongLevel(SongLevel level) {
    if (level == _songLevel) return;
    setState(() => _songLevel = level);
    _songRun.load(songAtLevel(_hardSong, level));
    _syncTicker();
  }

  /// The keys that work anywhere on the screen. Wrapping the screen in
  /// these also stops Space from "pressing" whichever button was
  /// clicked last, which is what Space does by default.
  Map<ShortcutActivator, VoidCallback> get _keys {
    void play() {
      if (_canPlay) _run.toggle();
    }

    void restart() {
      if (_canPlay) _run.restart();
    }

    void slower() => _run.nudgeSpeed(-1);
    void faster() => _run.nudgeSpeed(1);
    return {
      const SingleActivator(LogicalKeyboardKey.space): play,
      const SingleActivator(LogicalKeyboardKey.keyR): restart,
      const SingleActivator(LogicalKeyboardKey.keyL): _toggleLoop,
      const SingleActivator(LogicalKeyboardKey.minus): slower,
      const SingleActivator(LogicalKeyboardKey.numpadSubtract): slower,
      // Plus is Shift and the equals key. Either way means faster.
      const SingleActivator(LogicalKeyboardKey.equal): faster,
      const SingleActivator(LogicalKeyboardKey.equal, shift: true): faster,
      const SingleActivator(LogicalKeyboardKey.numpadAdd): faster,
    };
  }

  @override
  Widget build(BuildContext context) {
    final status = _inputStatus;
    return Scaffold(
      body: Room(
        child: CallbackShortcuts(
          // Off the stage there is nothing for the keys to do.
          bindings: _onStage ? _keys : const {},
          child: Focus(
            autofocus: true,
            child: Row(
              children: [
                SideRail(
                  area: _area,
                  onArea: _go,
                  instrument: _songRun.song.instrument,
                  onInstrument: _chooseInstrument,
                  status: status,
                  level: _level,
                  inputOpen: _inputOpen,
                  onInput: () => setState(() => _inputOpen = !_inputOpen),
                  accountEmail: widget.account.email,
                  onAccount: () => showAccountDialog(context, widget.account),
                  clipStarted: _clips?.started,
                ),
                Expanded(
                  child: Stack(
                    children: [
                      // The area leaving and the area arriving are both
                      // on screen for a moment, one fading out as the
                      // other fades in. The key is how the switcher
                      // knows a different area has been asked for.
                      AnimatedSwitcher(
                        duration: RiffMotion.settle,
                        transitionBuilder: (child, animation) {
                          return _slideIn(
                            child,
                            animation,
                            const Offset(0, 0.02),
                          );
                        },
                        layoutBuilder: (current, previous) => Stack(
                          fit: StackFit.expand,
                          children: [...previous, ?current],
                        ),
                        child: KeyedSubtree(
                          key: ValueKey(_area),
                          child: switch (_area) {
                            AppArea.home => _home(),
                            AppArea.library => _libraryPage(),
                            AppArea.create => _createPage(),
                            _ => _stagePage(),
                          },
                        ),
                      ),
                      if (_inputOpen)
                        // A click anywhere off the panel puts it away.
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _inputOpen = false),
                          ),
                        ),
                      Positioned(
                        left: 12,
                        top: 12,
                        bottom: 12,
                        width: InputPanel.width,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: AnimatedSwitcher(
                            duration: RiffMotion.slide,
                            transitionBuilder: (child, animation) {
                              return _slideIn(
                                child,
                                animation,
                                const Offset(-0.08, 0),
                              );
                            },
                            child: _inputOpen
                                ? _inputPanel(status)
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Fades [child] in while it slides the last little way into place
  /// from [from], which is a fraction of the child's own size.
  static Widget _slideIn(
    Widget child,
    Animation<double> animation,
    Offset from,
  ) {
    final eased = CurvedAnimation(parent: animation, curve: RiffMotion.ease);
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: Tween(begin: from, end: Offset.zero).animate(eased),
        child: child,
      ),
    );
  }

  Widget _home() {
    return HomeArea(
      song: _songRun.song,
      days: _store.streakDays,
      minutes: _store.practiceMinutes,
      onStage: () => _go(AppArea.songs),
      onOpenFile: _opening ? null : _open,
      onArea: _go,
    );
  }

  Widget _createPage() {
    final send = widget.create.send;
    return CreateForm(
      // The song as it was loaded, whatever level the stage shows.
      openSong: _hardSong,
      // Every level of a song has the same bars, so a bar missed at
      // Easy is the same bar of the song as loaded.
      missedBars: _songRun.missedBars(),
      signedIn: widget.account.email != null,
      left: widget.create.left,
      busy: _aiBusy,
      message: _aiMessage,
      onSignIn: () => showAccountDialog(context, widget.account),
      onMake: (ask) => _askAi(
        () => askForRiff(
          send: send,
          ask: ask,
          instrument: _songRun.song.instrument,
        ),
        _openCreated,
      ),
      onMakeNamed: (ask) => _askAi(
        () => askForNamedSong(
          send: send,
          ask: ask,
          instrument: _songRun.song.instrument,
        ),
        _openCreated,
      ),
      onAssist: (assist, ask) => _askAi(
        () => askForAssist(send: send, assist: assist, ask: ask),
        _openCreated,
      ),
    );
  }

  Widget _libraryPage() {
    return LibraryArea(
      library: _library,
      instrument: _songRun.song.instrument,
      onOpen: (item) {
        if (_openSong(item.song)) _go(AppArea.songs);
      },
      onRemove: _remove,
      onEdit: _editInBuild,
    );
  }

  Widget _inputPanel(InputStatus status) {
    // The panel is taller than a small window, so it can scroll.
    return SingleChildScrollView(
      child: InputPanel(
        status: status,
        instrument: _run.song.instrument,
        level: _level,
        tone: _tone,
        volume: _volume,
        speakerOn: _speakerOn,
        onSource: (source) => _reopenInput(() => _ear.choose(source)),
        onLookAgain: () => _reopenInput(_ear.restart),
        onVolume: (volume) {
          setState(() => _volume = volume);
          _ear.volume = volume;
        },
        onSpeaker: (on) {
          setState(() => _speakerOn = on);
          _ear.speakerOn = on;
        },
        measuredDelayMs: _measuredDelayMs,
        onTimingCheck: _checkTiming,
        onClose: () => setState(() => _inputOpen = false),
        clipStarted: _clips?.started,
        onClip: _clips == null ? null : _toggleClip,
      ),
    );
  }

  /// The stage and everything around it. Songs and Build share it:
  /// Build adds the chord book above the stage and plays the lane.
  Widget _practiceSwitch() {
    return PracticePageSwitch(
      pages: PracticePage.pagesFor(_songRun.song.instrument),
      page: _practicePage,
      onPage: (page) {
        // A scale left running would keep scrolling under Find.
        if (page == PracticePage.find) _practiceRun.pause();
        setState(() => _practicePage = page);
        if (page != PracticePage.find) _loadPractice();
      },
    );
  }

  /// A named note, with no stage under it. The played pitch is the answer.
  Widget _findPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _practiceSwitch(),
          const SizedBox(height: 28),
          FindNoteView(session: _find),
        ],
      ),
    );
  }

  Widget _stagePage() {
    if (_finding) return _findPage();
    final run = _run;
    final song = run.song;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _SongHeading(song: song)),
              if (!_building && !_practicing) ...[
                const SizedBox(width: 16),
                SizedBox(
                  width: 220,
                  child: SegmentSwitch<SongLevel>(
                    choices: SongLevel.values,
                    label: (level) => level.label,
                    choiceKey: (level) => Key('song-level-${level.name}'),
                    selected: _songLevel,
                    onSelected: _chooseSongLevel,
                  ),
                ),
                const SizedBox(width: 12),
                OpenMenu(
                  opening: _opening,
                  onTabFile: _open,
                  onPasteTab: _pasteTab,
                ),
              ],
              const SizedBox(width: 20),
              FeedbackStrip(run: run),
            ],
          ),
          const SizedBox(height: 16),
          if (_practicing) ...[
            _practiceSwitch(),
            const SizedBox(height: 14),
            if (_practicePage == PracticePage.scales)
              LineChoices(
                kind: _lineKind,
                onKind: (kind) => _chooseLine(kind: kind),
              )
            else if (_practicePage == PracticePage.chords)
              ChordChoices(
                step: _chordStep,
                onStep: (step) {
                  setState(() => _chordStep = step);
                  _loadPractice();
                },
              )
            else if (_practicePage == PracticePage.techniques)
              TechniqueChoices(
                kinds: _techniqueKinds,
                level: _techniqueLevel,
                onToggle: (kind) {
                  setState(() {
                    if (_techniqueKinds.contains(kind)) {
                      if (_techniqueKinds.length > 1) {
                        _techniqueKinds.remove(kind);
                      }
                    } else {
                      _techniqueKinds.add(kind);
                    }
                  });
                  _loadPractice();
                },
                onLevel: (level) {
                  setState(() => _techniqueLevel = level);
                  _loadPractice();
                },
              )
            else
              DrillChoices(
                pitchClass: _pitchClass,
                kind: _drillKind,
                bars: _drillBars,
                value: _noteValue,
                level: _drillLevel,
                onPitchClass: (pitchClass) =>
                    _chooseLine(pitchClass: pitchClass),
                onKind: (kind) {
                  setState(() => _drillKind = kind);
                  _loadPractice();
                },
                onBars: (bars) {
                  setState(() => _drillBars = bars);
                  _loadPractice();
                },
                onValue: (value) {
                  setState(() => _noteValue = value);
                  _loadPractice();
                },
                onLevel: (level) {
                  setState(() => _drillLevel = level);
                  _loadPractice();
                },
              ),
            const SizedBox(height: 14),
          ],
          if (_building)
            BuildPanel(
              draft: _draft,
              saved: identical(_savedLane, _draft.song),
              onSave: _saveLane,
              actions: [
                for (final assist in _laneAssists)
                  AssistButton(
                    assist: assist,
                    blocked: _aiBlocked ?? whyNot(assist, _laneAsk),
                    onPressed: () => _assistLane(assist),
                  ),
              ],
            ),
          _stage(run),
          const SizedBox(height: 16),
          TransportDock(
            run: run,
            enabled: _canPlay,
            loopFromBar: _loopFromBar,
            loopToBar: _loopToBar ?? song.bars.length - 1,
            onLoop: _toggleLoop,
            onLoopBars: _setLoopBars,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const _FingerLegend(),
              const Spacer(),
              if (song.band != null) ...[
                BandControls(
                  on: _store.bandOn,
                  onChanged: (on) {
                    setState(() => _store.bandOn = on);
                    _syncBand();
                  },
                  // A bass player has no second part to choose between.
                  seat: song.instrument == Instrument.guitar
                      ? _store.seat
                      : null,
                  onSeat: (seat) {
                    setState(() => _store.seat = seat);
                    _syncBand();
                  },
                  silentBecause: _bandSilentBecause,
                ),
                const SizedBox(width: 12),
              ],
              _NeckPicker(
                selected: _store.neck,
                onSelected: (neck) => setState(() => _store.neck = neck),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The stage, with the end-of-run card over its right side. The card
  /// stays off the left, where the last notes you played still show.
  Widget _stage(PracticeRun run) {
    return Stack(
      children: [
        DragTarget<LaneDrag>(
          onAcceptWithDetails: (details) {
            if (_building) _draft.drop(details.data, _draft.pieces.length);
          },
          builder: (context, candidate, _) => StageView(
            key: const Key('staff'),
            run: run,
            neck: _store.neck,
            dropHighlighted: _building && candidate.isNotEmpty,
          ),
        ),
        Positioned(
          top: 0,
          bottom: 0,
          right: 28,
          child: Center(
            child: RunSummaryCard(run: run, onTrouble: _troubleSpots),
          ),
        ),
      ],
    );
  }
}

class _SongHeading extends StatelessWidget {
  const _SongHeading({required this.song});

  final TabSong song;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          song.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: RiffText.title,
        ),
        const SizedBox(height: 4),
        Text(
          '${song.tempoBpm} bpm · ${song.instrument.label}',
          style: RiffText.label,
        ),
      ],
    );
  }
}

/// The three woods. Each chip shows a dot of its own board.
class _NeckPicker extends StatelessWidget {
  const _NeckPicker({required this.selected, required this.onSelected});

  final NeckTheme selected;
  final ValueChanged<NeckTheme> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final neck in neckThemes)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: TextButton.icon(
              onPressed: () => onSelected(neck),
              style: TextButton.styleFrom(
                foregroundColor: neck == selected
                    ? RiffColors.cream
                    : RiffColors.quiet,
                backgroundColor: neck == selected ? RiffColors.panelLit : null,
                side: BorderSide(
                  color: neck == selected
                      ? RiffColors.gold
                      : const Color(0x00000000),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              icon: DecoratedBox(
                decoration: BoxDecoration(
                  color: neck.wood,
                  shape: BoxShape.circle,
                  border: Border.all(color: RiffColors.lineStrong),
                ),
                child: const SizedBox.square(dimension: 14),
              ),
              label: Text(neck.name),
            ),
          ),
      ],
    );
  }
}

class _FingerLegend extends StatelessWidget {
  const _FingerLegend();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final finger in FrettingFinger.values) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: fingerColor[finger],
              shape: BoxShape.circle,
            ),
            child: const SizedBox.square(dimension: 12),
          ),
          const SizedBox(width: 6),
          Text(fingerLabel[finger]!, style: RiffText.label),
          const SizedBox(width: 16),
        ],
      ],
    );
  }
}
