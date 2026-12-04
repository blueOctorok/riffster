import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_note.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/models/technique.dart';
import 'package:riffster/music/drill_line.dart';
import 'package:riffster/music/place_on_neck.dart';
import 'package:riffster/music/technique_line.dart';

void main() {
  test('every technique lesson stays on the neck at every level', () {
    for (final instrument in Instrument.values) {
      for (final level in DrillLevel.values) {
        for (final kind in TechniqueKind.values) {
          final song = techniqueLine(
            instrument: instrument,
            kinds: {kind},
            level: level,
          );
          final reason = '${instrument.name} ${kind.name} ${level.name}';
          expect(song.notes, isNotEmpty, reason: reason);
          expect(song.lengthMs, greaterThan(50000), reason: reason);
          _onTheNeck(song.notes, song.instrument, reason);
          _movesMakeSense(song.notes, reason);
          _barsCover(song, reason);
        }
      }
    }
  });

  test('a mix takes turns and still fits the neck', () {
    final song = techniqueLine(
      instrument: Instrument.guitar,
      kinds: {
        TechniqueKind.hammerOn,
        TechniqueKind.bend,
        TechniqueKind.palmMute,
      },
      level: DrillLevel.medium,
    );
    expect(song.title, contains('hammer-ons'));
    expect(song.title, contains('bends'));
    _onTheNeck(song.notes, song.instrument, 'mix');
    _movesMakeSense(song.notes, 'mix');
  });
}

void _onTheNeck(List<TabNote> notes, Instrument instrument, String reason) {
  final open = instrument.openStringMidi;
  for (final note in notes) {
    expect(
      note.string,
      inInclusiveRange(1, instrument.stringCount),
      reason: reason,
    );
    expect(note.fret, inInclusiveRange(0, topPlacedFret), reason: reason);
    expect(open[note.string - 1] + note.fret, note.midi, reason: reason);
    final technique = note.technique;
    if (technique != null && technique.needsAFret) {
      expect(note.fret, greaterThan(0), reason: reason);
    }
  }
}

void _movesMakeSense(List<TabNote> notes, String reason) {
  final byTime = [...notes]..sort((a, b) => a.timeMs.compareTo(b.timeMs));
  for (var i = 0; i < byTime.length; i++) {
    final note = byTime[i];
    final attack = note.technique?.attack;
    if (attack != Attack.hammerOn &&
        attack != Attack.pullOff &&
        attack != Attack.legatoSlide) {
      continue;
    }
    TabNote? earlier;
    for (final other in byTime.take(i)) {
      if (other.string == note.string && other.timeMs < note.timeMs) {
        earlier = other;
      }
    }
    expect(earlier, isNotNull, reason: reason);
    final rise = note.fret - earlier!.fret;
    if (attack == Attack.hammerOn) {
      expect(rise, greaterThan(0), reason: reason);
    }
    if (attack == Attack.pullOff) expect(rise, lessThan(0), reason: reason);
    if (attack == Attack.legatoSlide) expect(rise, isNot(0), reason: reason);
  }
}

void _barsCover(TabSong song, String reason) {
  expect(song.bars, isNotEmpty, reason: reason);
  for (final bar in song.bars) {
    expect(bar.beats, 4, reason: reason);
  }
  expect(
    song.lengthMs,
    lessThanOrEqualTo(song.bars.last.endMs),
    reason: reason,
  );
}
