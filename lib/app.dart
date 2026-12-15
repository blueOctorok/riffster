import 'package:flutter/material.dart';

import 'account/account.dart';
import 'account/song_sync.dart';
import 'create/riffster_create.dart';
import 'data/library_store.dart';
import 'data/settings_store.dart';
import 'models/instrument.dart';
import 'screens/app_shell.dart';
import 'screens/instrument_chooser.dart';
import 'theme/riffster_theme.dart';

class RiffsterApp extends StatefulWidget {
  const RiffsterApp({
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
  final SongSync sync;
  final CreateService create;

  @override
  State<RiffsterApp> createState() => _RiffsterAppState();
}

class _RiffsterAppState extends State<RiffsterApp> {
  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return MaterialApp(
      title: 'Riffster',
      debugShowCheckedModeBanner: false,
      theme: riffsterTheme(),
      // The very first launch asks which instrument, when there is more
      // than one to offer. After that the answer is on disk and the app
      // opens on Home.
      // A cross-fade shows a little of whatever is behind the two
      // screens while both are half see-through. With nothing there,
      // that is black, and the fade dips dark in the middle. The room
      // color behind them makes the dip invisible.
      home: ColoredBox(
        color: RiffColors.room,
        child: AnimatedSwitcher(
          duration: RiffMotion.slide,
          child: store.instrument == null && offeredInstruments.length > 1
              ? InstrumentChooser(
                  onChosen: (instrument) {
                    setState(() => store.instrument = instrument);
                  },
                )
              : AppShell(
                  store: store,
                  library: widget.library,
                  account: widget.account,
                  sync: widget.sync,
                  create: widget.create,
                ),
        ),
      ),
    );
  }
}
