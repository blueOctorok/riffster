import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/import/text_tab.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/models/technique.dart';

/// Made up for these tests. It is nobody's song.
const _bassTab = '''
G|-----------------|-----------------|
D|-----------------|-----------------|
A|-----2---2-------|-----------------|
E|-0-------3h5-----|-0---0---0---0---|
''';

TabSong _bass(String text, {DashWorth dash = DashWorth.fitBars}) {
  return readTextTab(
    text,
    title: 'Pasted',
    tempoBpm: 120,
    playing: Instrument.bass,
    dash: dash,
  );
}

TabSong _guitar(String text) {
  return readTextTab(
    text,
    title: 'Pasted',
    tempoBpm: 120,
    playing: Instrument.guitar,
  );
}

String _refusal(void Function() read) {
  try {
    read();
  } on FormatException catch (error) {
    return error.message;
  }
  fail('The tab was read.');
}

void main() {
  test('four lines are a bass, and each bar is four beats', () {
    final song = _bass(_bassTab);

    expect(song.instrument, Instrument.bass);
    expect(song.title, 'Pasted');
    // 120 bpm: a bar is 2000 ms and a sixteenth is 125.
    expect(song.bars.map((bar) => (bar.startMs, bar.endMs)), [
      (0, 2000),
      (2000, 4000),
    ]);
    expect(song.notes.map((note) => (note.timeMs, note.midi)), [
      (0, 28),
      (500, 35),
      (1000, 35),
      (1000, 31),
      (1250, 33),
      (2000, 28),
      (2500, 28),
      (3000, 28),
      (3500, 28),
    ]);
    // The dash after each bar line is room, not a sixteenth.
    expect(song.notes.first.string, 4);
    expect(song.notes.first.fret, 0);
  });

  test('a note rings until the next one, and never past a bar', () {
    final song = _bass('''
G|-----------------|-----------------|
D|-----------------|-----------------|
A|-----------------|-----------------|
E|-3---5-----------|-----------------|
''');

    expect(song.notes.map((note) => note.durationMs), [500, 2000]);
  });

  test('six lines are a guitar, and the top line is the high string', () {
    final song = _guitar('''
e|-0---------------|
B|-----1-----------|
G|---------0-------|
D|-------------2---|
A|-3---------------|
E|-----------------|
''');

    expect(song.instrument, Instrument.guitar);
    expect(song.notes.map((note) => (note.timeMs, note.string, note.midi)), [
      (0, 1, 64),
      (0, 5, 48),
      (500, 2, 60),
      (1000, 3, 55),
      (1500, 4, 52),
    ]);
  });

  test('lyrics and chord names between the lines are skipped', () {
    final song = _bass('''
Verse 1
   Am            G
G|-----------------|
D|-----------------|
A|-0---------------|
E|-----------------|
  the words go here, and so on

x2
G|-----------------|
D|-----------------|
A|-----------------|
E|-3---------------|
''');

    // Two groups of four lines, one bar each, end to end.
    expect(song.bars, hasLength(2));
    expect(song.notes.map((note) => (note.timeMs, note.midi)), [
      (0, 33),
      (2000, 31),
    ]);
  });

  test('the marks become techniques', () {
    final song = _guitar(r'''
e|-----------------|-----------------|
B|-----------------|-----------------|
G|-5h7p5-/9-\7-----|-7b9-7b-7~-x-t12-|
D|-----------------|-----------------|
A|-----------------|-----------------|
E|-----------------|-----------------|
''');
    final techniques = [for (final note in song.notes) note.technique];

    expect(song.notes.map((note) => note.fret), [
      5,
      7,
      5,
      9,
      7,
      7,
      7,
      7,
      0,
      12,
    ]);
    expect(techniques[0], isNull);
    expect(techniques[1]!.attack, Attack.hammerOn);
    expect(techniques[2]!.attack, Attack.pullOff);
    expect(techniques[3]!.attack, Attack.legatoSlide);
    expect(techniques[4]!.attack, Attack.legatoSlide);
    // 7b9 reaches the pitch two frets up. A bare b is a full bend.
    expect(techniques[5]!.bend, const Bend(reach: BendReach.full));
    expect(techniques[6]!.bend, const Bend(reach: BendReach.full));
    expect(techniques[7]!.marks, {NoteMark.vibrato});
    expect(techniques[8]!.marks, {NoteMark.dead});
    expect(techniques[9]!.attack, Attack.tap);
  });

  test('a mark the hand cannot do is dropped, and the note is kept', () {
    final song = _guitar('''
e|-----------------|
B|-----------------|
G|-h5--0b--0~--5=7-|
D|-----------------|
A|-----------------|
E|-----------------|
''');

    // A hammer from nowhere, a bend and a vibrato on an open string,
    // and a sign nobody uses.
    expect(song.notes.map((note) => note.fret), [5, 0, 0, 5, 7]);
    expect(song.notes.map((note) => note.technique), everyElement(isNull));
  });

  test('twelve is one fret, and fifty-five is the fifth fret twice', () {
    final song = _bass('''
G|-12--55----------|
D|-----------------|
A|-----------------|
E|-----------------|
''');

    expect(song.notes.map((note) => note.fret), [12, 5, 5]);
    // One string plays one note at a time.
    expect(song.notes[2].timeMs, greaterThan(song.notes[1].timeMs));
  });

  test('a string with another name is tuned to it', () {
    final song = _guitar('''
e|-----------------|
B|-----------------|
G|-----------------|
D|-----------------|
A|-----------------|
D|-0---2-----------|
''');

    // Drop D: the low string is two semitones under E.
    expect(song.notes.map((note) => note.midi), [38, 40]);
    expect(song.notes.map((note) => note.string), [6, 6]);
  });

  test('with no bar lines, one dash is one step', () {
    const text = '''
G--------
D--------
A--------
E0-3-5-3-
''';

    final sixteenths = _bass(text);
    expect(sixteenths.notes.map((note) => note.timeMs), [0, 250, 500, 750]);
    expect(sixteenths.bars, hasLength(1));

    final eighths = _bass(text, dash: DashWorth.eighth);
    expect(eighths.notes.map((note) => note.timeMs), [0, 500, 1000, 1500]);
    // Eight dashes of an eighth are one bar, so this is still one.
    expect(eighths.bars, hasLength(1));
  });

  test('a fixed dash ignores where the bar lines were typed', () {
    final song = _bass(_bassTab, dash: DashWorth.sixteenth);

    // Seventeen dashes a bar, so thirty-four sixteenths: three bars.
    expect(song.notes.first.timeMs, 125);
    expect(song.bars, hasLength(3));
  });

  test('a bass tab is refused on guitar, and a guitar tab on bass', () {
    expect(
      _refusal(() => _guitar(_bassTab)),
      'A bass tab · switch to Bass to play it',
    );
    expect(
      _refusal(
        () => _bass('''
e|-0---|
B|-----|
G|-----|
D|-----|
A|-----|
E|-----|
'''),
      ),
      'A guitar tab · switch to Guitar to play it',
    );
  });

  test('what is not a tab is refused in plain words', () {
    expect(
      _refusal(() => _bass('Just some words.\nAnd more.')),
      contains('No tab lines found'),
    );
    expect(
      _refusal(
        () => _bass('''
B|-----|
G|-----|
D|-----|
A|-----|
E|--3--|
'''),
      ),
      contains('A group of 5 tab lines'),
    );
    expect(
      _refusal(
        () => _bass('''
G|-----|
D|-----|
A|-----|
E|-----|
'''),
      ),
      'That tab has lines but no fret numbers.',
    );
    // Tuned down to C: lower than the app listens for.
    expect(
      _refusal(
        () => _bass('''
G|-----|
D|-----|
A|-----|
C|-0---|
'''),
      ),
      contains('tuned lower'),
    );
  });
}
