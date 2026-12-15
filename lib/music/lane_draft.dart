import 'package:flutter/foundation.dart';

import '../models/band_chart.dart';
import '../models/instrument.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import 'band.dart';
import 'chord_lane.dart';
import 'lane_chart.dart';

/// The song being put together in Build: the lane, and everything that
/// turns it into a song.
///
/// Two kinds of change happen here. One changes the music, and [song]
/// is built again. The other only changes what the page is showing,
/// such as which note is selected. Listeners hear about both, and can
/// tell them apart because [song] is a new object only after the first
/// kind. That matters to the stage: loading a song clears its marks,
/// and picking a chip should not.
class LaneDraft extends ChangeNotifier {
  LaneDraft({required this._instrument}) {
    _song = _built();
  }

  /// The tempos Build offers.
  static const tempos = [60, 80, 100, 120];

  final _pieces = <LanePiece>[];
  Instrument _instrument;
  late TabSong _song;
  var _name = '';
  var _tempoBpm = 60;
  var _beatsPerBar = 4;
  BandFeel? _feel;
  var _typedChords = '';

  /// How long a new note or rest is.
  var _value = LaneValue.quarter;
  int? _selected;

  /// Which page of the book is open. Kept here and not in a widget, so
  /// leaving Build and coming back does not dump you on Open.
  var _showsNotes = false;
  var _group = ChordGroup.open;
  var _section = '';

  /// False after a change that should send the playhead back to the
  /// start. Taking a piece out is one: the place it held is gone.
  var _keepsPlace = true;

  List<LanePiece> get pieces => _pieces;
  Instrument get instrument => _instrument;
  TabSong get song => _song;
  String get name => _name;
  int get tempoBpm => _tempoBpm;
  int get beatsPerBar => _beatsPerBar;
  BandFeel? get feel => _feel;
  LaneValue get value => _value;
  int? get selected => _selected;
  bool get showsNotes => _showsNotes;
  ChordGroup get group => _group;
  String get section => _section;
  bool get keepsPlace => _keepsPlace;

  /// A song needs a name and something to play before it can be kept.
  bool get canSave => _name.trim().isNotEmpty && _pieces.isNotEmpty;

  bool get hasChordCards => _pieces.any((piece) => piece is LaneChord);

  /// The band's chart. Chord cards write it themselves. A lane of
  /// single notes has no chords to read, so the player types them.
  String get chords {
    if (!hasChordCards) return _typedChords;
    return chartFromLane(
      _pieces,
      tempoBpm: _tempoBpm,
      beatsPerBar: _beatsPerBar,
    );
  }

  /// What is wrong with the chart, or null when the band can play it
  /// or has not been asked to.
  String? get chartProblem => _feel == null ? null : bandChartProblem(chords);

  /// One bar at this tempo, which is how long a new chord card lasts.
  int get barMs => (_beatsPerBar * 60000 / _tempoBpm).round();

  set name(String name) {
    if (name == _name) return;
    _name = name;
    _musicChanged();
  }

  /// Every piece keeps its length in beats, so its milliseconds are
  /// scaled by how much the beat just changed.
  set tempoBpm(int tempoBpm) {
    if (tempoBpm == _tempoBpm) return;
    for (final piece in _pieces) {
      piece.durationMs = (piece.durationMs * _tempoBpm / tempoBpm).round();
    }
    _tempoBpm = tempoBpm;
    _musicChanged();
  }

  set beatsPerBar(int beats) {
    if (beats == _beatsPerBar) return;
    _beatsPerBar = beats;
    _musicChanged();
  }

  set feel(BandFeel? feel) {
    if (feel == _feel) return;
    _feel = feel;
    _musicChanged();
  }

  set typedChords(String chords) {
    if (chords == _typedChords) return;
    _typedChords = chords;
    _musicChanged();
  }

  set value(LaneValue value) {
    _value = value;
    notifyListeners();
  }

  set showsNotes(bool notes) {
    _showsNotes = notes;
    notifyListeners();
  }

  void showGroup(ChordGroup group) {
    _group = group;
    _section = '';
    notifyListeners();
  }

  set section(String section) {
    _section = section;
    notifyListeners();
  }

  void select(int index) {
    _selected = index;
    notifyListeners();
  }

  /// A card dropped from the book, or a chip moved along the lane.
  void drop(LaneDrag drag, int index) {
    final block = drag.block;
    if (block != null) {
      _pieces.insert(index, LaneChord(block, durationMs: barMs));
    } else {
      final from = drag.from;
      if (from == null || from == index || from + 1 == index) return;
      final placed = _pieces.removeAt(from);
      _pieces.insert(index > from ? index - 1 : index, placed);
    }
    _selected = null;
    _musicChanged();
  }

  /// Sets how long the piece at [index] lasts, to the nearest
  /// sixteenth. A length between two sixteenths cannot be counted.
  void setDuration(int index, int durationMs) {
    final sixteenthMs = 60000 / _tempoBpm / 4;
    final sixteenths = (durationMs / sixteenthMs).round().clamp(
      1,
      laneMaxMs ~/ sixteenthMs,
    );
    _pieces[index].durationMs = (sixteenths * sixteenthMs).round();
    _musicChanged();
  }

  void remove(int index) {
    _pieces.removeAt(index);
    final selected = _selected;
    if (selected == index) {
      _selected = null;
    } else if (selected != null && selected > index) {
      _selected = selected - 1;
    }
    _musicChanged(keepPlace: false);
  }

  void addNote(int string, int fret) {
    _pieces.add(
      LaneNote(string: string, fret: fret, durationMs: _value.msAt(_tempoBpm)),
    );
    _selected = _pieces.length - 1;
    _musicChanged();
  }

  void addRest() {
    _pieces.add(LaneRest(durationMs: _value.msAt(_tempoBpm)));
    _selected = null;
    _musicChanged();
  }

  /// Puts a ready-made run of notes on the end, such as a bass pattern.
  void addNotes(List<LaneNote> notes) {
    _pieces.addAll(notes);
    _selected = null;
    _musicChanged();
  }

  /// Puts whole bars on the end, starting on a bar line. [lane] is the
  /// new bars as pieces, and [chords] is what the band plays under them.
  void addBars(List<LanePiece> lane, {required String chords}) {
    List<LanePiece> whole(List<LanePiece> lane) {
      return toBarLine(lane, tempoBpm: _tempoBpm, beatsPerBar: _beatsPerBar);
    }

    // A typed chart starts over when it runs out. So it is written out
    // for the bars already here, and the new chords go after those.
    // Chord cards write their own chart and need nothing.
    if (!hasChordCards && _typedChords.trim().isNotEmpty) {
      _typedChords = [
        ...chartBars(_typedChords, _song.bars.length),
        chords,
      ].join(' | ');
    }
    // A new list, because an unpadded lane comes back as itself, and
    // clearing it would empty what is about to be put back.
    final all = [...whole(_pieces), ...whole(lane)];
    _pieces
      ..clear()
      ..addAll(all);
    _selected = null;
    _musicChanged();
  }

  /// Sets the technique of the selected note. Nothing else has one.
  void setTechnique(Technique? technique) {
    final index = _selected;
    if (index == null || index >= _pieces.length) return;
    final piece = _pieces[index];
    if (piece is! LaneNote) return;
    piece.technique = technique;
    _musicChanged();
  }

  /// Starts over for [instrument]. A lane is one instrument's strings
  /// and frets, so it cannot follow the player to the other one.
  void startOver(Instrument instrument) {
    _instrument = instrument;
    _pieces.clear();
    _name = '';
    _feel = null;
    _typedChords = '';
    _selected = null;
    // A bass has no chord book to show.
    _showsNotes = false;
    _musicChanged(keepPlace: false);
  }

  /// Opens a kept song for editing. [lane] is that song as lane
  /// pieces, from [laneFromSong].
  void open(TabSong song, List<LanePiece> lane) {
    _instrument = song.instrument;
    _pieces
      ..clear()
      ..addAll(lane);
    _name = song.title;
    _tempoBpm = song.tempoBpm;
    _beatsPerBar = song.bars.isNotEmpty && song.bars.first.beats == 3 ? 3 : 4;
    _feel = song.band?.feel;
    _typedChords = song.band?.chords ?? '';
    _selected = null;
    _musicChanged(keepPlace: false);
  }

  void _musicChanged({bool keepPlace = true}) {
    _keepsPlace = keepPlace;
    _song = _built();
    notifyListeners();
  }

  TabSong _built() {
    final feel = _feel;
    final chart = chords;
    return songFromLane(
      _pieces,
      tempoBpm: _tempoBpm,
      instrument: _instrument,
      beatsPerBar: _beatsPerBar,
      title: _name.trim(),
      band: feel == null || bandChartProblem(chart) != null
          ? null
          : BandChart(feel: feel, chords: chart),
    );
  }
}
