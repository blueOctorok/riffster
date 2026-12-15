import 'package:supabase/supabase.dart';

import '../data/library_store.dart';
import '../data/song_file.dart';
import 'account.dart';

/// The account's copy of the player's songs, as the sync needs it.
/// Each call is for whoever is signed in, and throws an [Exception]
/// when it cannot be done.
abstract interface class SongCloud {
  /// Keeps [body] as the song called [id], in place of any before it.
  Future<void> put(String id, Object body);
  Future<void> remove(String id);

  /// The id of every song the account has.
  Future<List<String>> ids();

  /// The songs called [ids], as they were put.
  Future<List<Object?>> bodies(List<String> ids);
}

/// Keeps the Library on this machine and the account's copy in step.
///
/// The machine is where songs are played from, so it never waits on
/// this. A change goes into the Library's outbox first and is sent
/// when it can be. A song made on a plane is sent the next time the
/// app has a network and a login.
class SongSync {
  SongSync({required this.library, required this.account, required this.cloud});

  final LibraryStore library;
  final Account account;
  final SongCloud cloud;

  /// The last run asked for, which may still be going.
  Future<bool> _last = Future.value(false);

  /// Sends what the account has not seen, then fetches what this
  /// machine lacks. True when a song arrived. It does nothing signed
  /// out, and it never throws: whatever could not be sent is still in
  /// the outbox for next time.
  ///
  /// Runs go one at a time. Each waits for the one before it, by
  /// chaining onto its future. A save made while a run is half done
  /// gets a run of its own after it, and two runs never send the same
  /// song at once.
  Future<bool> run() => _last = _last.then((_) => _once());

  Future<bool> _once() async {
    if (account.email == null) return false;
    await _send();
    try {
      final missing = library.missing(await cloud.ids());
      if (missing.isEmpty) return false;
      var arrived = false;
      for (final body in await cloud.bodies(missing)) {
        if (await library.keepFromAccount(body)) arrived = true;
      }
      return arrived;
    } on Exception {
      return false;
    }
  }

  Future<void> _send() async {
    for (final MapEntry(key: id, value: song) in library.outbox.entries) {
      // Each song is tried by itself, so one the server will not take
      // does not hold up the rest.
      try {
        if (song == null) {
          await cloud.remove(id);
        } else {
          await cloud.put(id, songToJson(song));
        }
        await library.markSent(id, song);
      } on Exception {
        // No network, or the login has run out. It stays in the outbox.
      }
    }
  }
}

/// The `songs` table in Riffster's Supabase project. Row security on
/// that table means a login only ever reaches its own rows, so nothing
/// here has to filter by user when reading or removing.
class SupabaseSongs implements SongCloud {
  SupabaseSongs(this._client);

  final SupabaseClient _client;

  @override
  Future<void> put(String id, Object body) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AccountException('Not signed in.');
    // An upsert is "add this row, or replace the one with the same
    // key". The key is the user and the song id together.
    await _client.from('songs').upsert({
      'user_id': user.id,
      'song_id': id,
      'body': body,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> remove(String id) async {
    await _client.from('songs').delete().eq('song_id', id);
  }

  @override
  Future<List<String>> ids() async {
    final rows = await _client.from('songs').select('song_id');
    return [for (final row in rows) row['song_id'] as String];
  }

  @override
  Future<List<Object?>> bodies(List<String> ids) async {
    final rows = await _client
        .from('songs')
        .select('body')
        .inFilter('song_id', ids);
    return [for (final row in rows) row['body']];
  }
}
