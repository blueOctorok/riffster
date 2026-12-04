import '../models/instrument.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import 'chord_book.dart';

/// A family in the chord book. The screen shows one family at a time.
enum ChordGroup { open, barre, seventh, sus, power, more }

extension ChordGroupLabel on ChordGroup {
  String get label => switch (this) {
    ChordGroup.open => 'Open',
    ChordGroup.barre => 'Barre',
    ChordGroup.seventh => 'Sevenths',
    ChordGroup.sus => 'Sus',
    ChordGroup.power => 'Power',
    ChordGroup.more => 'More',
  };

  /// One line under the chips, so the group says what you are looking at.
  String get blurb => switch (this) {
    ChordGroup.open => 'First position. No full barre.',
    ChordGroup.barre =>
      'One shape, moved up the neck. F is the first E-shape major.',
    ChordGroup.seventh => 'The chord plus its 7th. Dominant, minor, or major.',
    ChordGroup.sus =>
      'The 3rd steps aside. sus2 is a whole step up, sus4 is the 4th.',
    ChordGroup.power => 'Root and fifth. Move it to any fret.',
    ChordGroup.more => 'Diminished, augmented, and add9.',
  };
}

/// One card in the book. [label] is what the lane and the title show.
///
/// A barre that shares a name with an open chord gets the shape in the
/// label, so a dropped lane can say "Bm · Bm E-shape" and you can tell
/// the two grips apart.
class ChordBlock {
  const ChordBlock({
    required this.group,
    required this.grip,
    required this.label,
    this.section = '',
  });

  final ChordGroup group;
  final ChordGrip grip;
  final String label;

  /// Empty when the group is one grid. Barre, sevenths, and power
  /// split into a second row of chips, and this is which chip.
  final String section;
}

/// One thing on the lane: a chord, a single note, or a rest.
///
/// How long it lasts is the gap before the next attack, so dragging
/// the edge moves everything after it.
sealed class LanePiece {
  LanePiece({this.durationMs = chordHoldMs});

  int durationMs;
}

/// A chord sitting in the lane.
class LaneChord extends LanePiece {
  LaneChord(this.block, {super.durationMs});

  final ChordBlock block;
}

/// A single note. [technique] is whatever the chips last set.
class LaneNote extends LanePiece {
  LaneNote({
    required this.string,
    required this.fret,
    super.durationMs,
    this.technique,
  });

  final int string;
  final int fret;
  Technique? technique;
}

/// A stretch of silence. It moves the next attack later and plays nothing.
class LaneRest extends LanePiece {
  LaneRest({super.durationMs});
}

/// How long a new note is, at the lane's tempo.
enum LaneValue {
  quarter(label: '1/4'),
  eighth(label: '1/8'),
  sixteenth(label: '1/16');

  const LaneValue({required this.label});

  final String label;

  int msAt(int tempoBpm) {
    final quarter = 60000 / tempoBpm;
    final beats = switch (this) {
      LaneValue.quarter => quarter,
      LaneValue.eighth => quarter / 2,
      LaneValue.sixteenth => quarter / 4,
    };
    return beats.round();
  }
}

/// What a drag is carrying. A block is new. An index is a chip already
/// in the lane, and dropping it inserts it in front of the target.
class LaneDrag {
  const LaneDrag.block(this.block) : from = null;
  const LaneDrag.move(this.from) : block = null;

  final ChordBlock? block;
  final int? from;
}

/// The shortest and longest a lane item is allowed to ring.
///
/// 100 ms is a sixteenth at a brisk tempo. The old floor of 400 ms
/// would have rounded every sixteenth up to an eighth.
const laneMinMs = 100;
const laneMaxMs = 6000;

/// True when one finger is already on the fret the next shape needs.
bool fingerStays(ChordGrip from, ChordGrip to) {
  for (var string = 0; string < 6; string++) {
    final fret = from.frets[string];
    final finger = from.fingers[string];
    if (fret == null || fret == 0 || finger == null) continue;
    if (to.frets[string] == fret && to.fingers[string] == finger) return true;
  }
  return false;
}

/// The lane as a song. Chords sit end to end, after a short lead so the
/// first shape is visible before the playhead reaches it. The gap before
/// the next attack is this chord's duration, so a longer ring pushes the
/// chords after it later. The result is an ordinary note list.
TabSong songFromLane(
  List<LanePiece> lane, {
  int tempoBpm = 60,
  Instrument instrument = Instrument.guitar,
}) {
  final notes = <TabNote>[];
  var time = chordLeadMs;
  for (final placed in lane) {
    notes.addAll(_notesAt(placed, time, instrument));
    time += placed.durationMs;
  }
  final names = [
    for (final placed in lane)
      switch (placed) {
        LaneChord(:final block) => block.label,
        LaneNote(:final string, :final fret) => '$string:$fret',
        LaneRest() => '',
      },
  ].where((name) => name.isNotEmpty);
  return TabSong(
    title: names.isEmpty ? 'Changes' : names.join(' · '),
    tempoBpm: tempoBpm,
    instrument: instrument,
    notes: notes,
  );
}

/// The notes [placed] sounds at [time]. A rest sounds nothing.
List<TabNote> _notesAt(LanePiece placed, int time, Instrument instrument) {
  return switch (placed) {
    LaneChord(:final block, :final durationMs) => notesForGrip(
      block.grip,
      time,
      durationMs,
    ),
    LaneNote(:final string, :final fret, :final durationMs, :final technique) =>
      [
        TabNote(
          timeMs: time,
          string: string,
          fret: fret,
          durationMs: durationMs,
          midi: instrument.openStringMidi[string - 1] + fret,
          technique: technique,
        ),
      ],
    LaneRest() => const [],
  };
}
