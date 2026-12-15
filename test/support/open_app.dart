import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/account/account.dart';
import 'package:riffster/account/song_sync.dart';
import 'package:riffster/app.dart';
import 'package:riffster/create/riffster_create.dart';
import 'package:riffster/data/library_store.dart';
import 'package:riffster/data/settings_store.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/widgets/shell/app_area.dart';
import 'package:riffster/widgets/stage/stage_view.dart';

import 'app_fonts.dart';
import 'fake_account.dart';
import 'fake_cloud.dart';
import 'fake_create.dart';

/// Opens the app in a window of [size], as a player who has already
/// answered the first-launch question with [instrument], and goes to
/// [area]. Most tests are about the stage, so that is Songs unless
/// the test says otherwise.
Future<SettingsStore> openApp(
  WidgetTester tester, {
  Instrument? instrument = Instrument.guitar,
  AppArea area = AppArea.songs,
  Size size = const Size(1264, 681),
  LibraryStore? library,
  Account? account,
  SongCloud? cloud,
  CreateService? create,
}) async {
  // The test font's letters are wide squares. In those, the wordmark
  // alone is wider than the rail, so the app is drawn in its own type.
  await tester.runAsync(loadAppFonts);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final store = SettingsStore.inMemory(instrument: instrument);
  // Signed out with an empty account, unless the test brings its own.
  library ??= LibraryStore.inMemory();
  account ??= FakeAccount();
  await tester.pumpWidget(
    RiffsterApp(
      store: store,
      library: library,
      account: account,
      sync: SongSync(
        library: library,
        account: account,
        cloud: cloud ?? FakeCloud(),
      ),
      create: create ?? FakeCreate(),
    ),
  );
  // The app opens on Home, or on the chooser when no instrument is set.
  if (instrument != null && area != AppArea.home) await goTo(tester, area);
  return store;
}

/// Presses [area] on the rail and waits for the move to finish.
Future<void> goTo(WidgetTester tester, AppArea area) async {
  await tester.tap(find.byKey(Key('area-${area.name}')));
  await tester.pumpAndSettle();
}

/// Whether the rail lets you press [area].
bool canGoTo(WidgetTester tester, AppArea area) {
  final button = find.byKey(Key('area-${area.name}'));
  return tester.widget<TextButton>(button).onPressed != null;
}

StageView stageOf(WidgetTester tester) {
  return tester.widget<StageView>(find.byKey(const Key('staff')));
}

/// Scrolls [finder] into view and presses it.
Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}
