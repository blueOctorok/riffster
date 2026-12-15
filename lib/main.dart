import 'package:flutter/material.dart';

import 'account/song_sync.dart';
import 'account/supabase_account.dart';
import 'app.dart';
import 'create/riffster_create.dart';
import 'data/library_store.dart';
import 'data/settings_store.dart';

Future<void> main() async {
  // Reading the settings and the Library talks to Windows, and Flutter
  // has to be set up before anything can do that.
  WidgetsFlutterBinding.ensureInitialized();
  // All three are read at once. `.wait` on a record of futures gives
  // back a record of results, each with its own type. The login is
  // read from its file and does not wait on the network.
  final (store, library, account) = await (
    SettingsStore.open(),
    LibraryStore.open(),
    SupabaseAccount.open(),
  ).wait;
  runApp(
    RiffsterApp(
      store: store,
      library: library,
      account: account,
      sync: SongSync(
        library: library,
        account: account,
        // The same connection the login uses, so every request for a
        // song carries that login.
        cloud: SupabaseSongs(account.client),
      ),
      create: RiffsterCreate(account: account),
    ),
  );
}
