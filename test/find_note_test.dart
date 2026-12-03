import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/audio/pitch.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/music/find_note.dart';
import 'package:riffster/music/place_on_neck.dart';

void main() {
  test('anywhere accepts any octave, and a miss stays on the note', () {
    final session = FindNote(instrument: Instrument.bass, seed: 1);
    final asked = session.asked;

    session.play(null);
    expect(session.found, 0);
    expect(session.asked, asked);

    session.play(asked + 24);
    expect(session.gotIt, isTrue);
    expect(session.found, 1);
    expect(session.asked, isNot(asked));

    final next = session.asked;
    session.play((next + 1) % 12);
    expect(session.gotIt, isFalse);
    expect(session.found, 1);
    expect(session.heard, (next + 1) % 12);
    expect(session.asked, next);
  });

  test('this octave wants that exact pitch', () {
    final session = FindNote(instrument: Instrument.bass, seed: 4);
    session.setExact(true);
    final range = placedRange(Instrument.bass);

    expect(session.asked, inInclusiveRange(range.lowest, range.highest));
    session.play(session.asked + 12);
    expect(session.found, 0);
    expect(session.heard, session.asked + 12);

    final asked = session.asked;
    session.play(asked);
    expect(session.found, 1);
    expect(session.gotIt, isTrue);
    expect(session.asked, isNot(asked));
    expect(findNoteName(asked, exact: true), pitchName(asked));
  });

  test('the same seed asks the same questions', () {
    final first = FindNote(instrument: Instrument.guitar, seed: 9);
    final second = FindNote(instrument: Instrument.guitar, seed: 9);
    expect(first.asked, second.asked);
    first.play(first.asked);
    second.play(second.asked);
    expect(first.asked, second.asked);
  });

  test('every exact note is on the neck', () {
    for (final instrument in Instrument.values) {
      final session = FindNote(instrument: instrument, seed: 3);
      session.setExact(true);
      final range = placedRange(instrument);
      for (var i = 0; i < 40; i++) {
        expect(session.asked, inInclusiveRange(range.lowest, range.highest));
        final name = findNoteName(session.asked, exact: false);
        expect(name, matches(RegExp(r'^[A-G]#?$')));
        session.play(session.asked);
      }
    }
  });
}
