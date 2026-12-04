import '../models/band_chart.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import 'place_on_neck.dart';

/// How hard a shipped song is. The song is written once, at hard.
enum SongLevel {
  easy(label: 'Easy'),
  medium(label: 'Medium'),
  hard(label: 'Hard');

  const SongLevel({required this.label});

  final String label;
}

/// The same song with techniques taken off by the level.
///
/// Medium keeps a hammer-on, a pull-off, a slide, a palm mute, and an
/// accent. Easy keeps none. A bend that comes off becomes the note it
/// was bending to, so the pitch the player was aiming at is what is
/// written. Hard is the song itself.
TabSong songAtLevel(TabSong song, SongLevel level) {
  if (level == SongLevel.hard) return song;
  return TabSong(
    title: song.title,
    tempoBpm: song.tempoBpm,
    instrument: song.instrument,
    bars: song.bars,
    band: song.band,
    notes: [for (final note in song.notes) _easier(note, level)],
  );
}

/// Techniques that suit [feel], attached after the notes have frets.
///
/// A hammer-on written in the riff text can only be placed when the
/// note before it landed on a string that can also play this pitch.
/// The placer chooses that string, so the mark goes on afterwards,
/// and only where the frets already make it playable. A plain note
/// is left plain.
List<TabNote> techniquesForFeel(
  List<TabNote> notes,
  BandFeel feel, {
  required bool melody,
}) {
  final marked = <TabNote>[];
  TabNote? before;
  var index = 0;
  var bent = false;
  for (final note in notes) {
    // Two notes at one moment are a chord. The second one does not
    // hammer on from the first.
    if (before != null && note.timeMs == before.timeMs) {
      marked.add(
        _marked(
          note,
          feel == BandFeel.gallop
              ? const Technique(marks: {NoteMark.palmMute})
              : null,
        ),
      );
      continue;
    }
    final chosen = _choose(
      note,
      before,
      feel,
      melody: melody,
      index: index,
      bent: bent,
    );
    if (chosen?.bend != null) bent = true;
    marked.add(_marked(note, chosen));
    before = note;
    index++;
  }
  return marked;
}

Technique? _choose(
  TabNote note,
  TabNote? before,
  BandFeel feel, {
  required bool melody,
  required int index,
  required bool bent,
}) {
  final rise = before != null && before.string == note.string
      ? note.fret - before.fret
      : null;
  switch (feel) {
    case BandFeel.gallop:
      return const Technique(marks: {NoteMark.palmMute});
    case BandFeel.funk:
      if (rise != null && rise != 0) {
        return const Technique(attack: Attack.legatoSlide);
      }
      return _slur(rise, index);
    case BandFeel.punk:
      // The note on the beat, every bar of four eighths.
      if (index % 4 == 0) return const Technique(marks: {NoteMark.accent});
      return null;
    case BandFeel.rock:
    case BandFeel.shuffle:
    case BandFeel.reggae:
    case BandFeel.soul:
    case BandFeel.swing:
    case BandFeel.disco:
    case BandFeel.latin:
    case BandFeel.ballad:
    case BandFeel.hipHop:
    case BandFeel.waltz:
      final sings = melody || feel == BandFeel.ballad;
      // One bend in the song. More than that and the easy line, which
      // plays the note the bend was going to, stops being the tune.
      if (sings && !bent && note.fret >= 2 && note.durationMs >= 700) {
        return const Technique(
          bend: Bend(reach: BendReach.half),
          marks: {NoteMark.vibrato},
        );
      }
      if (sings && note.fret > 0 && note.durationMs >= 500) {
        return const Technique(marks: {NoteMark.vibrato});
      }
      return _slur(rise, index);
  }
}

/// A small move on one string, on every other note, so a line is not
/// all slurred.
Technique? _slur(int? rise, int index) {
  if (rise == null || index.isOdd) return null;
  if (rise >= 1 && rise <= 4) {
    return const Technique(attack: Attack.hammerOn);
  }
  if (rise <= -1 && rise >= -4) {
    return const Technique(attack: Attack.pullOff);
  }
  return null;
}

TabNote _easier(TabNote note, SongLevel level) {
  var fret = note.fret;
  var midi = note.midi;
  final bend = note.technique?.bend;
  if (bend != null && note.fret > 0) {
    final landed = note.fret + bend.reach.halfSteps;
    // Past the frets the placer will use, the bent-to note cannot be
    // written, so the written pitch stays and the bend is simply gone.
    if (landed <= topPlacedFret) {
      fret = landed;
      midi = note.midi + bend.reach.halfSteps;
    }
  }
  return _marked(note, _kept(note.technique, level), fret: fret, midi: midi);
}

/// Medium's list. Anything else, including the bend, is dropped.
Technique? _kept(Technique? technique, SongLevel level) {
  if (technique == null || level == SongLevel.easy) return null;
  final attack = switch (technique.attack) {
    Attack.hammerOn ||
    Attack.pullOff ||
    Attack.legatoSlide ||
    Attack.shiftSlide => technique.attack,
    Attack.picked || Attack.tap => Attack.picked,
  };
  final marks = {
    for (final mark in technique.marks)
      if (mark == NoteMark.palmMute || mark == NoteMark.accent) mark,
  };
  final kept = Technique(attack: attack, marks: marks);
  return kept.isPlain ? null : kept;
}

TabNote _marked(TabNote note, Technique? technique, {int? fret, int? midi}) {
  return TabNote(
    timeMs: note.timeMs,
    string: note.string,
    fret: fret ?? note.fret,
    durationMs: note.durationMs,
    midi: midi ?? note.midi,
    finger: note.finger,
    technique: technique,
  );
}
