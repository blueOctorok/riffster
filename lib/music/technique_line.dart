import '../models/band_chart.dart';
import '../models/instrument.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import 'drill_line.dart';

/// One thing the Techniques page can put on the neck.
enum TechniqueKind {
  hammerOn(label: 'Hammer', title: 'hammer-ons'),
  pullOff(label: 'Pull', title: 'pull-offs'),
  legato(label: 'Legato', title: 'legato'),
  slide(label: 'Slide', title: 'slides'),
  bend(label: 'Bend', title: 'bends'),
  vibrato(label: 'Vibrato', title: 'vibrato'),
  tremolo(label: 'Tremolo', title: 'tremolo'),
  tap(label: 'Tap', title: 'taps'),
  palmMute(label: 'Palm', title: 'palm mutes'),
  dead(label: 'Mute', title: 'fret-hand mutes'),
  accent(label: 'Accent', title: 'accents'),
  doubleStop(label: 'Doubles', title: 'double stops'),
  powerChord(label: 'Power', title: 'power chords');

  const TechniqueKind({required this.label, required this.title});

  final String label;
  final String title;
}

/// How long a technique sitting runs, at 80 bpm. A minute of playing.
const techniqueSittingMs = 60000;

/// [kinds] played up the neck and back, about a minute long.
///
/// Easy is quarter notes and small moves. Medium is eighth notes.
/// Hard is sixteenths and the wider bends. Several kinds take turns,
/// one bar each, so a mix is still one line.
TabSong techniqueLine({
  required Instrument instrument,
  required Set<TechniqueKind> kinds,
  DrillLevel level = DrillLevel.easy,
  int tempoBpm = 80,
}) {
  final chosen = kinds.isEmpty ? {TechniqueKind.hammerOn} : kinds;
  final order = [
    for (final kind in TechniqueKind.values)
      if (chosen.contains(kind)) kind,
  ];
  final beatMs = 60000 / tempoBpm;
  final stepMs = switch (level) {
    DrillLevel.easy => beatMs,
    DrillLevel.medium => beatMs / 2,
    DrillLevel.hard => beatMs / 4,
  };
  final notes = <TabNote>[];
  var time = 0.0;
  var bar = 0;
  while (time < techniqueSittingMs) {
    final kind = order[bar % order.length];
    notes.addAll(
      _bar(
        instrument: instrument,
        kind: kind,
        level: level,
        timeMs: time.round(),
        stepMs: stepMs,
        beatMs: beatMs,
        bar: bar,
      ),
    );
    time += beatMs * 4;
    bar++;
  }
  final title = order.map((kind) => kind.title).join(', ');
  return TabSong(
    title: title,
    tempoBpm: tempoBpm,
    instrument: instrument,
    band: const BandChart(feel: BandFeel.rock, chords: 'G5'),
    notes: notes,
  ).withCommonTimeBars();
}

List<TabNote> _bar({
  required Instrument instrument,
  required TechniqueKind kind,
  required DrillLevel level,
  required int timeMs,
  required double stepMs,
  required double beatMs,
  required int bar,
}) {
  final string = _stringFor(instrument, bar);
  final reach = switch (level) {
    DrillLevel.easy => 2,
    DrillLevel.medium => 2,
    DrillLevel.hard => 3,
  };
  // Room left above this fret so a hammer, a tap, or a fifth still
  // lands on the neck. Clamping afterwards would turn a fifth into
  // a unison once the fret hit 12.
  final room = switch (kind) {
    TechniqueKind.tap => reach + 2,
    TechniqueKind.bend => 2,
    TechniqueKind.powerChord || TechniqueKind.doubleStop => 2,
    TechniqueKind.hammerOn ||
    TechniqueKind.pullOff ||
    TechniqueKind.legato ||
    TechniqueKind.slide => reach,
    TechniqueKind.vibrato ||
    TechniqueKind.tremolo ||
    TechniqueKind.palmMute ||
    TechniqueKind.dead ||
    TechniqueKind.accent => 0,
  };
  final fret = (3 + (bar % 5) * 2).clamp(1, 12 - room);
  return switch (kind) {
    TechniqueKind.hammerOn => _pair(
      instrument,
      string,
      fret,
      fret + reach,
      timeMs,
      stepMs,
      arrival: const Technique(attack: Attack.hammerOn),
    ),
    TechniqueKind.pullOff => _pair(
      instrument,
      string,
      fret + reach,
      fret,
      timeMs,
      stepMs,
      arrival: const Technique(attack: Attack.pullOff),
    ),
    TechniqueKind.legato => [
      ..._pair(
        instrument,
        string,
        fret,
        fret + reach,
        timeMs,
        stepMs,
        arrival: const Technique(attack: Attack.hammerOn),
      ),
      ..._pair(
        instrument,
        string,
        fret + reach,
        fret,
        timeMs + (stepMs * 2).round(),
        stepMs,
        arrival: const Technique(attack: Attack.pullOff),
      ),
    ],
    TechniqueKind.slide => _pair(
      instrument,
      string,
      fret,
      fret + reach,
      timeMs,
      stepMs,
      arrival: const Technique(attack: Attack.legatoSlide),
    ),
    TechniqueKind.bend => [
      _at(
        instrument,
        string,
        fret + 2,
        timeMs,
        beatMs.round(),
        technique: Technique(
          bend: Bend(
            reach: switch (level) {
              DrillLevel.easy => BendReach.half,
              DrillLevel.medium => BendReach.full,
              DrillLevel.hard => BendReach.oneAndAHalf,
            },
          ),
        ),
      ),
    ],
    TechniqueKind.vibrato => [
      _at(
        instrument,
        string,
        fret,
        timeMs,
        (beatMs * 2).round(),
        technique: const Technique(marks: {NoteMark.vibrato}),
      ),
    ],
    TechniqueKind.tremolo => [
      _at(
        instrument,
        string,
        fret,
        timeMs,
        (beatMs * 2).round(),
        technique: const Technique(marks: {NoteMark.tremoloPicking}),
      ),
    ],
    TechniqueKind.tap => _pair(
      instrument,
      string,
      fret,
      fret + reach + 2,
      timeMs,
      stepMs,
      arrival: const Technique(attack: Attack.tap),
    ),
    TechniqueKind.palmMute => _chug(
      instrument,
      string,
      fret,
      timeMs,
      stepMs,
      beatMs,
      const Technique(marks: {NoteMark.palmMute}),
    ),
    TechniqueKind.dead => _chug(
      instrument,
      string,
      fret,
      timeMs,
      stepMs,
      beatMs,
      const Technique(marks: {NoteMark.dead}),
    ),
    TechniqueKind.accent => _chug(
      instrument,
      string,
      fret,
      timeMs,
      stepMs,
      beatMs,
      const Technique(marks: {NoteMark.accent}),
    ),
    TechniqueKind.doubleStop => _pairAtOnce(
      instrument,
      string,
      fret,
      timeMs,
      beatMs.round(),
      gap: 2,
    ),
    TechniqueKind.powerChord => _pairAtOnce(
      instrument,
      string,
      fret,
      timeMs,
      beatMs.round(),
      gap: 2,
      fifth: true,
    ),
  };
}

/// Low strings first, then up, then back down.
int _stringFor(Instrument instrument, int bar) {
  final count = instrument.stringCount;
  final trip = count * 2 - 2;
  final step = trip == 0 ? 0 : bar % trip;
  final fromLow = step < count ? step : trip - step;
  return count - fromLow;
}

List<TabNote> _pair(
  Instrument instrument,
  int string,
  int from,
  int to,
  int timeMs,
  double stepMs, {
  required Technique arrival,
}) {
  return [
    _at(instrument, string, from, timeMs, stepMs.round(), technique: null),
    _at(
      instrument,
      string,
      to,
      timeMs + stepMs.round(),
      stepMs.round(),
      technique: arrival,
    ),
  ];
}

List<TabNote> _chug(
  Instrument instrument,
  int string,
  int fret,
  int timeMs,
  double stepMs,
  double beatMs,
  Technique technique,
) {
  final notes = <TabNote>[];
  var time = timeMs.toDouble();
  while (time < timeMs + beatMs * 4 - 1) {
    final startMs = time.round();
    time += stepMs;
    notes.add(
      _at(
        instrument,
        string,
        fret,
        startMs,
        // Up to where the next one starts, and not the step rounded by
        // itself. A sixteenth at 80 is 187.5 ms. Rounding the start
        // and the length apart made the last note of the bar end a
        // millisecond into the next one, and the line grew an empty
        // bar at the end.
        time.round() - startMs,
        technique: technique,
      ),
    );
  }
  return notes;
}

/// Two notes at one moment. A double stop is a third up on the next
/// string. A power chord is a fifth, two frets up on that string.
List<TabNote> _pairAtOnce(
  Instrument instrument,
  int string,
  int fret,
  int timeMs,
  int durationMs, {
  int gap = 2,
  bool fifth = false,
}) {
  final upper = string <= 1 ? string + 1 : string - 1;
  final upperFret = fifth ? fret + 2 : fret + gap;
  return [
    _at(instrument, string, fret, timeMs, durationMs, technique: null),
    _at(instrument, upper, upperFret, timeMs, durationMs, technique: null),
  ];
}

TabNote _at(
  Instrument instrument,
  int string,
  int fret,
  int timeMs,
  int durationMs, {
  required Technique? technique,
}) {
  final placed = fret.clamp(1, 12);
  return TabNote(
    timeMs: timeMs,
    string: string,
    fret: placed,
    durationMs: durationMs,
    midi: instrument.openStringMidi[string - 1] + placed,
    technique: technique,
  );
}
