import 'dart:collection';
import 'dart:math' as math;

import '../models/band_chart.dart';
import '../models/instrument.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import 'chord_book.dart';
import 'chord_catalog.dart';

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

/// How finely the lane is cut: 24 steps to a beat. That holds a
/// sixteenth and a triplet exactly, so neither is bent to fit.
const laneStepsPerBeat = 24;

/// Where each piece of [lane] starts, in steps from the lane's first
/// beat, with the end of the last piece as one more entry.
///
/// A piece's length is kept in milliseconds, and a sixteenth at 80 bpm
/// is 187.5 of them. Adding rounded lengths end to end drifts: after
/// thirty bars the notes are a sixteenth off their bar lines. So each
/// length is turned into whole steps first, and only the steps are
/// added up. The rounding happens once per piece and never piles up.
List<int> laneSteps(List<LanePiece> lane, {required int tempoBpm}) {
  final stepMs = 60000 / tempoBpm / laneStepsPerBeat;
  final starts = [0];
  for (final placed in lane) {
    final steps = (placed.durationMs / stepMs).round();
    starts.add(starts.last + (steps < 1 ? 1 : steps));
  }
  return starts;
}

/// [lane] with a rest on the end that takes it up to its next bar
/// line. A lane that already ends on one comes back as it is.
///
/// Whole bars put on the end of a lane have to start on a bar line, or
/// every one of them is heard off the beat.
List<LanePiece> toBarLine(
  List<LanePiece> lane, {
  required int tempoBpm,
  required int beatsPerBar,
}) {
  final barSteps = beatsPerBar * laneStepsPerBeat;
  final over = laneSteps(lane, tempoBpm: tempoBpm).last % barSteps;
  if (over == 0) return lane;
  final stepMs = 60000 / tempoBpm / laneStepsPerBeat;
  return [...lane, LaneRest(durationMs: ((barSteps - over) * stepMs).round())];
}

/// The lane as a song. Pieces sit end to end, after a short lead so the
/// first shape is visible before the playhead reaches it. The gap before
/// the next attack is this piece's duration, so a longer ring pushes the
/// pieces after it later.
///
/// The bar lines come from [tempoBpm] and [beatsPerBar], starting where
/// the lane does. The last bar is whole even when the lane stops inside
/// it. [title] is the name the player gave it. Without one the song is
/// named after what is in it.
TabSong songFromLane(
  List<LanePiece> lane, {
  int tempoBpm = 60,
  Instrument instrument = Instrument.guitar,
  int beatsPerBar = 4,
  String title = '',
  BandChart? band,
}) {
  final stepMs = 60000 / tempoBpm / laneStepsPerBeat;
  int msAt(int step) => chordLeadMs + (step * stepMs).round();
  final steps = laneSteps(lane, tempoBpm: tempoBpm);
  final notes = <TabNote>[];
  for (var i = 0; i < lane.length; i++) {
    final time = msAt(steps[i]);
    notes.addAll(
      _notesAt(lane[i], time, msAt(steps[i + 1]) - time, instrument),
    );
  }
  final names = [
    for (final placed in lane)
      switch (placed) {
        LaneChord(:final block) => block.label,
        LaneNote(:final string, :final fret) => '$string:$fret',
        LaneRest() => '',
      },
  ].where((name) => name.isNotEmpty);
  final barSteps = beatsPerBar * laneStepsPerBeat;
  return TabSong(
    title: title.isNotEmpty
        ? title
        : names.isEmpty
        ? 'Changes'
        : names.join(' · '),
    tempoBpm: tempoBpm,
    instrument: instrument,
    notes: notes,
    band: band,
    bars: [
      for (var bar = 0; bar * barSteps < steps.last; bar++)
        SongBar(
          startMs: msAt(bar * barSteps),
          endMs: msAt((bar + 1) * barSteps),
          beats: beatsPerBar,
        ),
    ],
  );
}

/// The lane a song could have been built from: [songFromLane] run
/// backwards. Null when the lane cannot hold the song, which is a
/// stack of notes that is not a card in the chord book.
///
/// The file keeps notes, not lane pieces, so a piece's length is read
/// from the notes. A note lasts until the next one starts. When it
/// stops sounding well before that, the silence is a rest.
List<LanePiece>? laneFromSong(TabSong song) {
  // A tree map hands the times back in order.
  final byTime = SplayTreeMap<int, List<TabNote>>();
  for (final note in song.notes) {
    byTime.putIfAbsent(note.timeMs, () => []).add(note);
  }
  final times = byTime.keys.toList();
  final lane = <LanePiece>[];
  // Where the lane has got to. A built song starts after the lead. A
  // song from anywhere else starts at its first bar line.
  var at = song.bars.isEmpty ? chordLeadMs : song.bars.first.startMs;
  // The last note has no next note to run up to, so the end of the
  // last bar stands in for one.
  final endMs = song.bars.isEmpty ? 0 : song.bars.last.endMs;
  for (var i = 0; i < times.length; i++) {
    final notes = byTime[times[i]]!;
    if (times[i] - at >= laneMinMs) {
      lane.add(LaneRest(durationMs: times[i] - at));
    }
    final sounds = notes.first.durationMs;
    final gap = i + 1 < times.length
        ? times[i + 1] - times[i]
        : math.max(sounds, endMs - times[i]);
    // Riff text gives every note 85% of its length, so that much air
    // is how the note was written and not a rest someone asked for.
    final isWrittenAir = (gap * 0.85 - sounds).abs() <= 1;
    final fillsTheGap = gap - sounds < laneMinMs || isWrittenAir;
    final durationMs = fillsTheGap ? gap : sounds;
    final piece = _pieceFor(notes, durationMs, song.instrument);
    if (piece == null) return null;
    lane.add(piece);
    at = times[i] + durationMs;
  }
  return lane;
}

LanePiece? _pieceFor(
  List<TabNote> notes,
  int durationMs,
  Instrument instrument,
) {
  if (notes.length == 1) {
    final note = notes.single;
    return LaneNote(
      string: note.string,
      fret: note.fret,
      durationMs: durationMs,
      technique: note.technique,
    );
  }
  // The chord book is guitar shapes.
  if (instrument != Instrument.guitar) return null;
  final frets = List<int?>.filled(6, null);
  for (final note in notes) {
    if (note.string < 1 || note.string > 6) return null;
    frets[note.string - 1] = note.fret;
  }
  final block = _blockByFrets[_fretKey(frets)];
  return block == null ? null : LaneChord(block, durationMs: durationMs);
}

/// Every card by the frets it holds. Two cards can hold the same frets
/// under two names, and the one the book lists first wins. Reversed,
/// because a later entry in a map literal replaces an earlier one.
final _blockByFrets = {
  for (final block in chordBlocks.reversed) _fretKey(block.grip.frets): block,
};

String _fretKey(List<int?> frets) => frets.join(',');

/// The notes [placed] sounds at [time], for [durationMs]. A rest
/// sounds nothing.
List<TabNote> _notesAt(
  LanePiece placed,
  int time,
  int durationMs,
  Instrument instrument,
) {
  return switch (placed) {
    LaneChord(:final block) => notesForGrip(block.grip, time, durationMs),
    LaneNote(:final string, :final fret, :final technique) => [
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
