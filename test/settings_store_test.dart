import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/settings_store.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';

void main() {
  test('a day counts when you play, and a gap breaks the streak', () {
    var today = DateTime(2026, 11, 15);
    final store = SettingsStore.inMemory(clock: () => today);

    expect(store.streakDays, 0);
    expect(store.practiceMinutes, 0);

    store.addPractice(const Duration(minutes: 2));
    expect(store.streakDays, 1);
    expect(store.practiceMinutes, 2);

    // The same day does not add another day.
    store.addPractice(const Duration(seconds: 30));
    expect(store.streakDays, 1);
    expect(store.practiceMinutes, 2);

    today = DateTime(2026, 11, 16);
    // Yesterday's streak still shows before today's practice.
    expect(store.streakDays, 1);
    store.addPractice(const Duration(minutes: 1));
    expect(store.streakDays, 2);

    today = DateTime(2026, 11, 18);
    expect(store.streakDays, 0);
    store.addPractice(const Duration(minutes: 1));
    expect(store.streakDays, 1);
    expect(store.practiceMinutes, 4);
  });

  test('practice is still there after the file is read again', () {
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}riffster-settings-test.json',
    );
    if (file.existsSync()) file.deleteSync();
    addTearDown(() {
      if (file.existsSync()) file.deleteSync();
    });

    final today = DateTime(2026, 11, 15);
    final store = SettingsStore.fromFile(file, clock: () => today);
    store.addPractice(const Duration(minutes: 3));

    final again = SettingsStore.fromFile(file, clock: () => today);
    expect(again.streakDays, 1);
    expect(again.practiceMinutes, 3);
  });

  test('the band and your seat are remembered', () {
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}riffster-band-test.json',
    );
    if (file.existsSync()) file.deleteSync();
    addTearDown(() {
      if (file.existsSync()) file.deleteSync();
    });

    final store = SettingsStore.fromFile(file);
    // A new player gets the band, and plays the chords under it.
    expect(store.bandOn, isTrue);
    expect(store.seat, BandSeat.rhythm);

    store.bandOn = false;
    store.seat = BandSeat.lead;

    final again = SettingsStore.fromFile(file);
    expect(again.bandOn, isFalse);
    expect(again.seat, BandSeat.lead);
  });

  test('a saved instrument is remembered, and an unknown one is not', () {
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}riffster-bass-test.json',
    );
    file.writeAsStringSync('{"instrument": "bass"}');
    addTearDown(file.deleteSync);

    expect(SettingsStore.fromFile(file).instrument, Instrument.bass);

    file.writeAsStringSync('{"instrument": "guitar"}');
    expect(SettingsStore.fromFile(file).instrument, Instrument.guitar);

    // Null is "not chosen yet". An instrument the app does not offer
    // reads that way.
    file.writeAsStringSync('{"instrument": "banjo"}');
    expect(SettingsStore.fromFile(file).instrument, isNull);
  });
}
