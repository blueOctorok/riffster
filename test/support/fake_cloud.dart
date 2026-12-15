import 'dart:convert';

import 'package:riffster/account/song_sync.dart';

/// The account's songs, kept in memory for tests. Nothing is sent
/// anywhere.
class FakeCloud implements SongCloud {
  /// What the account holds: each song's id and its JSON as text, the
  /// way it would cross the wire. Keeping text means a song comes back
  /// as plain maps and lists, never as the objects that went in.
  final songs = <String, String>{};

  /// True while there is no network: every call fails.
  var offline = false;

  /// Ids the server refuses to take, while the rest go through.
  final refused = <String>{};

  /// Every call made, in order, such as `put low-road-bass`.
  final calls = <String>[];

  /// Puts [body] on the account as if another machine had sent it.
  void seed(String id, Object body) => songs[id] = jsonEncode(body);

  @override
  Future<void> put(String id, Object body) async {
    _call('put $id');
    if (refused.contains(id)) throw Exception('Refused $id.');
    songs[id] = jsonEncode(body);
  }

  @override
  Future<void> remove(String id) async {
    _call('remove $id');
    songs.remove(id);
  }

  @override
  Future<List<String>> ids() async {
    _call('ids');
    return songs.keys.toList();
  }

  @override
  Future<List<Object?>> bodies(List<String> ids) async {
    _call('bodies ${ids.join(' ')}');
    return [
      for (final id in ids)
        if (songs[id] case final text?) jsonDecode(text),
    ];
  }

  void _call(String call) {
    if (offline) throw Exception('No network.');
    calls.add(call);
  }
}
