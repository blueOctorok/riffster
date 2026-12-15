import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/tab_song.dart';
import '../music/song_level.dart';
import 'library_item.dart';
import 'originals.dart';
import 'song_file.dart';

/// Every song the player can come back to, and the best score on each.
///
/// The songs that ship with the app are in the program itself. A part
/// opened from a file is written to a `library` folder in the app's own
/// data folder, one small file per song, so it opens again without the
/// file it came from. The scores for all of them sit beside those, in
/// one `scores.json`.
///
/// Like the settings, a missing or damaged file is skipped and never
/// stops the app from opening.
///
/// Whatever changes the Library changes the copy in memory at once and
/// hands back a future for the write to disk. The app does not wait on
/// it. A test does, so it can look at the file.
class LibraryStore {
  LibraryStore._(this._folder);

  /// A library that forgets when the app closes. Tests use this so they
  /// never touch the disk.
  LibraryStore.inMemory() : _folder = null;

  static Future<LibraryStore> open() async {
    final support = await getApplicationSupportDirectory();
    return openIn(Directory('${support.path}/library'));
  }

  /// Reads the Library kept in [folder], which need not exist yet.
  static Future<LibraryStore> openIn(Directory folder) async {
    final store = LibraryStore._(folder);
    await store._read();
    return store;
  }

  final Directory? _folder;
  final _yours = <String, LibraryItem>{};

  /// For each song, the best share of notes played on time at each
  /// speed. Both are whole percents: `{"low-road-bass": {"70": 96}}`
  /// is 96% on time at 70% speed.
  final _best = <String, Map<int, int>>{};

  /// The ids saved or removed since the account last heard. It is on
  /// disk as `pending.json`, so a change made with no network is still
  /// sent after the app has been closed and opened.
  final _outbox = <String>{};

  /// The player's own songs by title, then the ones that came with the
  /// app.
  List<LibraryItem> get items {
    final yours = _yours.values.toList()
      ..sort((a, b) => a.song.title.compareTo(b.song.title));
    return [
      ...yours,
      // A song of the player's own with the same name stands in for
      // the one that came with the app.
      for (final item in builtInSongs)
        if (!_yours.containsKey(item.id)) item,
    ];
  }

  /// [song] under a title the Library does not have yet: the one it
  /// came with, or that and the first number that is free, as in
  /// "Riff in E 2". Saving it then replaces nothing.
  TabSong withFreeTitle(TabSong song) {
    final taken = {for (final item in items) item.id};
    var named = song;
    for (var number = 2; taken.contains(libraryIdOf(named)); number++) {
      named = song.withTitle('${song.title} $number');
    }
    return named;
  }

  /// Keeps [song], in place of any song with the same title on the same
  /// instrument.
  Future<void> save(TabSong song) async {
    final item = LibraryItem(song: song, source: SongSource.yours);
    _yours[item.id] = item;
    _outbox.add(item.id);
    await (_write('${item.id}.json', songToJson(song)), _writeOutbox()).wait;
  }

  /// Takes one of the player's own songs out, with its scores.
  ///
  /// With [keepOnAccount] the account is not told, so its copy comes
  /// back the next time the songs are fetched. That is what removing
  /// a song while signed out does.
  Future<void> remove(LibraryItem item, {bool keepOnAccount = false}) async {
    if (_yours.remove(item.id) == null) return;
    for (final level in SongLevel.values) {
      _best.remove(_scoreKey(item.id, level));
    }
    // An id in the outbox with no song on the machine reads as "take
    // this off the account". Keeping the account's copy means the id
    // must not be left in there.
    if (keepOnAccount) {
      _outbox.remove(item.id);
    } else {
      _outbox.add(item.id);
    }
    await (_delete('${item.id}.json'), _writeScores(), _writeOutbox()).wait;
  }

  /// What the account has not seen yet: each id, with the song to send
  /// or null for one that was removed.
  Map<String, TabSong?> get outbox {
    return {for (final id in _outbox) id: _yours[id]?.song};
  }

  /// The account now has [id] as [song], or no longer has it when
  /// [song] is null.
  Future<void> markSent(String id, TabSong? song) async {
    // Saved again while that one was on its way. The newer one still
    // has to go, so the id stays.
    if (!identical(_yours[id]?.song, song)) return;
    _outbox.remove(id);
    await _writeOutbox();
  }

  /// The ones of [accountIds] this machine should fetch: not here, and
  /// not waiting to be taken off the account.
  List<String> missing(Iterable<String> accountIds) {
    return [
      for (final id in accountIds)
        if (!_yours.containsKey(id) && !_outbox.contains(id)) id,
    ];
  }

  /// Keeps a song that came down from the account. It is not put in
  /// the outbox, because the account is where it came from. False when
  /// [body] is not a song.
  Future<bool> keepFromAccount(Object? body) async {
    final song = songFromJson(body);
    if (song == null) return false;
    final item = LibraryItem(song: song, source: SongSource.yours);
    _yours[item.id] = item;
    await _write('${item.id}.json', songToJson(song));
    return true;
  }

  /// The best score at each speed [id] has been played at, fastest
  /// first. Empty for a song that has not been played through.
  List<({int speedPercent, int onTimePercent})> bestScores(String id) {
    final bySpeed = _best[id] ?? const {};
    final speeds = bySpeed.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final speed in speeds)
        (speedPercent: speed, onTimePercent: bySpeed[speed]!),
    ];
  }

  /// The best share of notes on time at [level], at any speed.
  ///
  /// Null when that level has never been played through. A score saved
  /// before levels existed is the hard one: it was stored under the
  /// plain song id, which is still the hard key.
  int? bestOnTime(String id, SongLevel level) {
    final bySpeed = _best[_scoreKey(id, level)];
    if (bySpeed == null || bySpeed.isEmpty) return null;
    var best = 0;
    for (final score in bySpeed.values) {
      if (score > best) best = score;
    }
    return best;
  }

  /// Notes a finished run of the song called [id] at [level]. Only a
  /// score better than the one kept for that speed changes anything,
  /// and a song that is not in the Library keeps no score. Hard is
  /// stored under the plain id, so older score files still match.
  Future<void> recordRun(
    String id, {
    required double speed,
    required double accuracy,
    SongLevel level = SongLevel.hard,
  }) async {
    if (!items.any((item) => item.id == id)) return;
    final speedPercent = (speed * 100).round();
    final onTimePercent = (accuracy * 100).round();
    final bySpeed = _best.putIfAbsent(_scoreKey(id, level), () => {});
    if (onTimePercent <= (bySpeed[speedPercent] ?? -1)) return;
    bySpeed[speedPercent] = onTimePercent;
    await _writeScores();
  }

  Future<void> _read() async {
    final folder = _folder!;
    if (!await folder.exists()) return;
    await for (final file in folder.list()) {
      if (file is! File || !file.path.endsWith('.json')) continue;
      final json = await _decoded(file);
      final name = file.uri.pathSegments.last;
      if (name == _scoresFile) {
        _readScores(json);
        continue;
      }
      if (name == _outboxFile) {
        if (json is List) _outbox.addAll(json.whereType<String>());
        continue;
      }
      final song = songFromJson(json);
      if (song == null) continue;
      final item = LibraryItem(song: song, source: SongSource.yours);
      _yours[item.id] = item;
    }
  }

  void _readScores(Object? json) {
    if (json is! Map) return;
    for (final MapEntry(key: id, value: bySpeed) in json.entries) {
      if (id is! String || bySpeed is! Map) continue;
      _best[id] = {
        for (final MapEntry(key: speed, value: onTime) in bySpeed.entries)
          // The `?` drops the entry when the key is not a number.
          if (speed is String && onTime is int) ?int.tryParse(speed): onTime,
      };
    }
  }

  Future<void> _writeScores() {
    return _write(_scoresFile, {
      for (final MapEntry(key: id, value: bySpeed) in _best.entries)
        // JSON only allows text as a key, so the speed is written as text.
        id: {
          for (final MapEntry(key: speed, value: onTime) in bySpeed.entries)
            '$speed': onTime,
        },
    });
  }

  Future<void> _writeOutbox() => _write(_outboxFile, _outbox.toList());

  /// The worst a failed write can cost is the last song or score, and
  /// the copy in memory is right until the app closes.
  Future<void> _write(String name, Object json) async {
    final folder = _folder;
    if (folder == null) return;
    try {
      await folder.create(recursive: true);
      await File('${folder.path}/$name').writeAsString(jsonEncode(json));
    } on FileSystemException {
      // A full or read-only disk. The Library still works until the
      // app closes.
    }
  }

  Future<void> _delete(String name) async {
    final folder = _folder;
    if (folder == null) return;
    try {
      await File('${folder.path}/$name').delete();
    } on FileSystemException {
      // Already gone, which is what was wanted.
    }
  }
}

const _scoresFile = 'scores.json';
const _outboxFile = 'pending.json';

/// Hard keeps the plain id, so a score file from before levels still
/// belongs to the hard song.
String _scoreKey(String id, SongLevel level) {
  if (level == SongLevel.hard) return id;
  return '$id@${level.name}';
}

Future<Object?> _decoded(File file) async {
  try {
    return jsonDecode(await file.readAsString());
  } on FormatException {
    return null;
  } on FileSystemException {
    return null;
  }
}
