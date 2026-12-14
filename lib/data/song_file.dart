import '../models/band_chart.dart';
import '../models/fretting_finger.dart';
import '../models/instrument.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import '../music/band.dart';

/// A song as it is written to a Library file.
///
/// A long song is thousands of notes, so a note is a short list and not
/// a named map: `[time, string, fret, length, pitch, finger]`, and a
/// seventh entry when the note has a technique. A bar is
/// `[start, end, beats]`. That keeps a file a fifth of the size.
Map<String, Object?> songToJson(TabSong song) {
  return {
    'title': song.title,
    'instrument': song.instrument.name,
    'tempoBpm': song.tempoBpm,
    'bars': [
      for (final bar in song.bars) [bar.startMs, bar.endMs, bar.beats],
    ],
    'notes': [for (final note in song.notes) _noteRow(note)],
    // Left out when the song plays alone, so a file from before bands
    // and a file written today look the same for such a song.
    if (song.band case final band?)
      'band': {
        'feel': band.feel.name,
        'chords': band.chords,
        'bassPlaysTheLine': band.bassPlaysTheLine,
      },
  };
}

/// Reads what [songToJson] wrote. Null for anything else, so one bad
/// file is skipped and the rest of the Library still opens.
TabSong? songFromJson(Object? json) {
  if (json is! Map) return null;
  final title = json['title'];
  final instrument = Instrument.values.asNameMap()[json['instrument']];
  final tempo = json['tempoBpm'];
  final bars = json['bars'];
  final notes = json['notes'];
  if (title is! String ||
      instrument == null ||
      tempo is! int ||
      bars is! List ||
      notes is! List) {
    return null;
  }
  final readBars = [for (final bar in bars) _barFrom(bar)];
  final readNotes = [for (final note in notes) _noteFrom(note)];
  // One row that does not read means the file was cut off, or was not
  // written by this app. Half a song is worse than none.
  if (readBars.contains(null) || readNotes.contains(null)) return null;
  return TabSong(
    title: title,
    instrument: instrument,
    tempoBpm: tempo,
    bars: readBars.nonNulls.toList(),
    notes: readNotes.nonNulls.toList(),
    band: _bandFrom(json['band']),
  );
}

/// The band a file names, or null. A band is an extra: a feel this
/// version does not know, or a chart it cannot play, drops the band
/// and keeps the song.
BandChart? _bandFrom(Object? json) {
  if (json case {'feel': final String name, 'chords': final String chords}) {
    final feel = BandFeel.values.asNameMap()[name];
    if (feel == null || bandChartProblem(chords) != null) return null;
    return BandChart(
      feel: feel,
      chords: chords,
      bassPlaysTheLine: json['bassPlaysTheLine'] == true,
    );
  }
  return null;
}

// `row case [final int a, ...]` asks three things in one go: is this a
// list, is it exactly this long, and is each entry this type. Only when
// all are true do the names on the left exist.
SongBar? _barFrom(Object? row) {
  if (row case [final int startMs, final int endMs, final int beats]) {
    return SongBar(startMs: startMs, endMs: endMs, beats: beats);
  }
  return null;
}

/// Six numbers for a plain note. A seventh string when it has a
/// technique, so a file from before techniques still reads.
List<Object?> _noteRow(TabNote note) {
  final code = techniqueCode(note.technique);
  return [
    note.timeMs,
    note.string,
    note.fret,
    note.durationMs,
    note.midi,
    // By name, so the file still reads if the fingers are ever
    // listed in another order.
    note.finger?.name,
    ?code,
  ];
}

TabNote? _noteFrom(Object? row) {
  if (row is! List || (row.length != 6 && row.length != 7)) return null;
  if (row[0] is! int ||
      row[1] is! int ||
      row[2] is! int ||
      row[3] is! int ||
      row[4] is! int) {
    return null;
  }
  final finger = row[5];
  if (finger != null && finger is! String) return null;
  Technique? technique;
  if (row.length == 7) {
    final code = row[6];
    if (code is! String) return null;
    try {
      technique = techniqueFromCode(code);
    } on FormatException {
      return null;
    }
  }
  return TabNote(
    timeMs: row[0] as int,
    string: row[1] as int,
    fret: row[2] as int,
    durationMs: row[3] as int,
    midi: row[4] as int,
    finger: FrettingFinger.values.asNameMap()[finger],
    technique: technique,
  );
}
