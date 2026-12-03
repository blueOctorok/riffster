import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/band_chart.dart';
import '../models/instrument.dart';
import '../theme/neck_theme.dart';

/// The few things the app remembers between launches: which instrument
/// you play, which wood the board is, whether the band plays and which
/// guitar part is yours, the delay measured on each input, and how long
/// you have been playing.
///
/// They live in one small JSON file in the app's own data folder. A
/// missing or damaged file is the same as a first launch, so a bad save
/// can never stop the app from opening.
class SettingsStore {
  /// A store that forgets when the app closes. Tests use this so they
  /// never touch the disk. [clock] is the day a test wants it to be.
  SettingsStore.inMemory({Instrument? instrument, DateTime Function()? clock})
    : _file = null,
      _clock = clock ?? DateTime.now {
    // Set in the body so the call stays `instrument:`. An initializing
    // formal would publish the private field name.
    _instrument = instrument;
  }

  /// Reads [file], the same way the app reads its own settings.
  SettingsStore.fromFile(File file, {DateTime Function()? clock})
    : _file = file,
      _clock = clock ?? DateTime.now {
    _load();
  }

  static Future<SettingsStore> open() async {
    final folder = await getApplicationSupportDirectory();
    return SettingsStore.fromFile(File('${folder.path}/settings.json'));
  }

  void _load() {
    final file = _file;
    if (file == null) return;
    try {
      final saved = jsonDecode(file.readAsStringSync());
      if (saved is! Map) return;
      final instrument = Instrument.values.asNameMap()[saved['instrument']];
      // An instrument that is switched off for now reads as none, and
      // the app opens on the one that is offered.
      _instrument = offeredInstruments.contains(instrument) ? instrument : null;
      _neck = neckThemes.firstWhere(
        (neck) => neck.name == saved['neck'],
        orElse: () => ebonyNeck,
      );
      if (saved['band'] case final bool on) _bandOn = on;
      _seat = BandSeat.values.asNameMap()[saved['seat']] ?? _seat;
      final delays = saved['inputDelaysMs'];
      if (delays is Map) {
        for (final MapEntry(:key, :value) in delays.entries) {
          if (key is String && value is num) {
            _inputDelaysMs[key] = value.toDouble();
          }
        }
      }
      final played = saved['practiceMs'];
      if (played is int && played > 0) _practiceMs = played;
      final streak = saved['streakDays'];
      if (streak is int && streak > 0) _streakDays = streak;
      final last = saved['lastPracticeDay'];
      if (last is String) _lastPracticeDay = last;
    } on Exception {
      // No file yet, or one that cannot be read. Start fresh.
    }
  }

  final File? _file;
  final DateTime Function() _clock;
  Instrument? _instrument;
  NeckTheme _neck = ebonyNeck;
  var _bandOn = true;
  var _seat = BandSeat.rhythm;
  final _inputDelaysMs = <String, double>{};

  /// Milliseconds a run has actually been playing, across every launch.
  var _practiceMs = 0;

  /// Practice that has not been written yet. The file is updated every
  /// few seconds, not every frame.
  var _unsavedMs = 0;

  /// How many days in a row practice has happened, as of [last day].
  var _streakDays = 0;

  /// The last day that counted, as `2026-11-15`. Null before the first.
  String? _lastPracticeDay;

  /// Null until the first launch's question has been answered.
  Instrument? get instrument => _instrument;

  set instrument(Instrument? value) {
    _instrument = value;
    _save();
  }

  NeckTheme get neck => _neck;

  set neck(NeckTheme value) {
    _neck = value;
    _save();
  }

  /// Whether the band plays behind the songs that have one.
  bool get bandOn => _bandOn;

  set bandOn(bool value) {
    _bandOn = value;
    _save();
  }

  /// The guitar part the player has taken. The band plays the other.
  BandSeat get seat => _seat;

  set seat(BandSeat value) {
    _seat = value;
    _save();
  }

  /// How far behind the string an input was measured to be, or null
  /// when the timing check has not been run on it. [route] names the
  /// input and the way Windows opened it.
  double? inputDelayMs(String route) => _inputDelaysMs[route];

  void setInputDelayMs(String route, double delayMs) {
    _inputDelaysMs[route] = delayMs;
    _save();
  }

  /// Whole minutes of playing. A leftover half minute is still the
  /// minute it is inside, so 90 seconds reads as 1.
  int get practiceMinutes => _practiceMs ~/ 60000;

  /// Days in a row, counting today. Yesterday's streak still shows,
  /// because the day is not missed until it ends. A gap of two days
  /// reads as none until you play again.
  int get streakDays {
    final last = _lastPracticeDay;
    if (last == null || _streakDays == 0) return 0;
    final today = _day(_clock());
    if (last == today || last == _dayBefore(today)) return _streakDays;
    return 0;
  }

  /// Adds the time a run was actually playing. Sitting on a screen
  /// does not count. A stalled frame is capped at a second, so a
  /// sleep does not become an hour of practice.
  void addPractice(Duration elapsed) {
    final ms = elapsed.inMilliseconds;
    if (ms <= 0) return;
    _practiceMs += ms;
    _unsavedMs += ms;
    final newDay = _markToday();
    if (newDay || _unsavedMs >= 5000) flush();
  }

  /// Writes anything still held in memory. Called when the app closes.
  void flush() {
    if (_file == null) return;
    _unsavedMs = 0;
    _save();
  }

  /// True when today is a new day in the streak.
  bool _markToday() {
    final today = _day(_clock());
    if (_lastPracticeDay == today) return false;
    _streakDays = _lastPracticeDay == _dayBefore(today) ? _streakDays + 1 : 1;
    _lastPracticeDay = today;
    return true;
  }

  static String _day(DateTime time) {
    final local = time.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  static String _dayBefore(String day) {
    final parts = day.split('-').map(int.parse).toList();
    final date = DateTime(
      parts[0],
      parts[1],
      parts[2],
    ).subtract(const Duration(days: 1));
    return _day(date);
  }

  void _save() {
    final text = jsonEncode({
      'instrument': _instrument?.name,
      'neck': _neck.name,
      'band': _bandOn,
      'seat': _seat.name,
      'inputDelaysMs': _inputDelaysMs,
      'practiceMs': _practiceMs,
      'streakDays': _streakDays,
      'lastPracticeDay': _lastPracticeDay,
    });
    // Sync, so closing the app cannot leave the write unfinished.
    // The file is a few lines. A failure is a first launch next time.
    try {
      _file?.writeAsStringSync(text);
    } on FileSystemException {
      // The folder can be locked or missing. Nothing else can be done.
    }
  }
}
