import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/library_store.dart';
import 'package:riffster/models/instrument.dart';

import 'support/open_app.dart';

/// Made up for these tests. It is nobody's song.
const _bassTab = '''
G|-----------------|
D|-----------------|
A|-----2---2-------|
E|-0-----------3---|
''';

Future<void> _openPaste(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('open-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open-paste-tab')));
  await tester.pumpAndSettle();
}

String _line(WidgetTester tester) {
  return tester.widget<Text>(find.byKey(const Key('paste-line'))).data!;
}

bool _canOpen(WidgetTester tester) {
  final open = find.byKey(const Key('paste-open'));
  return tester.widget<FilledButton>(open).onPressed != null;
}

void main() {
  testWidgets('Open offers a tab file and a pasted tab', (tester) async {
    await openApp(tester, instrument: Instrument.bass);
    final button = find.byKey(const Key('open-menu'));
    final closed = tester.getRect(button);

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Tab file'), findsOneWidget);
    expect(find.text('Paste a tab'), findsOneWidget);
    // The menu hangs off the button. The heading row does not move.
    expect(tester.getRect(button), closed);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pasted tab lands on the stage and in the Library', (
    tester,
  ) async {
    final library = LibraryStore.inMemory();
    await openApp(tester, instrument: Instrument.bass, library: library);
    await _openPaste(tester);

    expect(_line(tester), 'Paste a tab above.');
    expect(_canOpen(tester), isFalse);

    await tester.enterText(find.byKey(const Key('paste-text')), _bassTab);
    await tester.pump();
    expect(_line(tester), '1 bar · 4 notes · give it a name');
    expect(_canOpen(tester), isFalse);

    await tester.enterText(find.byKey(const Key('paste-name')), 'Low Road');
    await tester.enterText(find.byKey(const Key('paste-tempo')), '90');
    await tester.pump();
    expect(_line(tester), '1 bar · 4 notes');

    await tester.tap(find.byKey(const Key('paste-open')));
    await tester.pumpAndSettle();

    final song = stageOf(tester).run.song;
    expect(song.title, 'Low Road');
    expect(song.tempoBpm, 90);
    expect(song.instrument, Instrument.bass);
    expect(song.notes.map((note) => note.midi), [28, 35, 35, 31]);
    expect(library.items.map((item) => item.song.title), contains('Low Road'));
  });

  testWidgets('the dialog says why a tab cannot be opened', (tester) async {
    await openApp(tester, instrument: Instrument.guitar);
    final before = stageOf(tester).run.song;
    await _openPaste(tester);
    await tester.enterText(find.byKey(const Key('paste-name')), 'Low Road');

    await tester.enterText(find.byKey(const Key('paste-text')), _bassTab);
    await tester.pump();
    expect(_line(tester), 'A bass tab · switch to Bass to play it');
    expect(_canOpen(tester), isFalse);

    await tester.enterText(find.byKey(const Key('paste-text')), 'la la la');
    await tester.pump();
    expect(_line(tester), contains('No tab lines found'));

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(stageOf(tester).run.song, same(before));
  });

  testWidgets('what a dash is worth changes the count', (tester) async {
    await openApp(tester, instrument: Instrument.bass);
    await _openPaste(tester);
    await tester.enterText(find.byKey(const Key('paste-text')), _bassTab);
    await tester.enterText(find.byKey(const Key('paste-name')), 'Low Road');
    await tester.pump();
    expect(_line(tester), '1 bar · 4 notes');

    // Seventeen dashes of an eighth are a little over two bars.
    await tester.tap(find.byKey(const Key('paste-dash-eighth')));
    await tester.pump();
    expect(_line(tester), '3 bars · 4 notes');
  });
}
