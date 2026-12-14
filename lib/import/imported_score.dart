import 'dart:math';

import '../models/fretting_finger.dart';
import '../models/instrument.dart';
import '../models/tab_note.dart';
import '../models/tab_song.dart';
import '../models/technique.dart';
import '../music/melody_on_bass.dart';
import '../music/part_names.dart';
import '../music/place_on_neck.dart';
import '../music/position_fingering.dart';

/// A Guitar Pro or MusicXML file after alphaTab has turned it into
/// plain numbers.
class ImportedScore {
  const ImportedScore({
    required this.title,
    required this.tempoBpm,
    required this.tracks,
    this.bars = const [],
  });

  final String title;
  final int tempoBpm;
  final List<ImportedTrack> tracks;

  /// Where the file's bar lines fall. Every part shares them.
  final List<SongBar> bars;

  factory ImportedScore.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['tracks'];
    if (rawTracks is! List) {
      throw const FormatException('The file reader did not return any tracks.');
    }

    final tracks = <ImportedTrack>[];
    for (final raw in rawTracks) {
      if (raw is! Map) continue;
      final track = Map<String, dynamic>.from(
        raw.map((key, value) => MapEntry(key.toString(), value)),
      );
      final notes = _notesFromJson(track['notes']);
      if (notes.isEmpty) continue;
      final name = track['name'];
      final tuning = track['tuning'];
      tracks.add(
        ImportedTrack(
          name: name is String && name.trim().isNotEmpty
              ? name.trim()
              : 'Guitar',
          notes: notes,
          tuning: tuning is List
              ? [for (final pitch in tuning.whereType<num>()) pitch.round()]
              : _standardGuitar,
        ),
      );
    }

    final title = json['title'];
    final tempo = json['tempoBpm'];
    return ImportedScore(
      title: title is String ? title.trim() : '',
      tempoBpm: tempo is num && tempo > 0 ? tempo.round() : 120,
      tracks: namePlayableParts(tracks),
      bars: _barsFromJson(json['bars']),
    );
  }

  /// This score with a neck for each part that was written as notes on
  /// a stave and nothing else, when every one of its notes is already
  /// on that neck. For a MusicXML file, where a guitar part often has
  /// no tab under it. A Guitar Pro part with no strings is a voice or a
  /// keyboard, and is left alone.
  ImportedScore withNotationOnTheNeck() {
    return ImportedScore(
      title: title,
      tempoBpm: tempoBpm,
      bars: bars,
      tracks: [for (final track in tracks) track._onItsNeck() ?? track],
    );
  }

  /// [track] as it is written in the file. The stage has to have a staff
  /// for it, so this is only for a part whose [ImportedTrack.instrument]
  /// is known.
  TabSong toSong(ImportedTrack track, {required String fallbackTitle}) {
    final instrument = track.instrument!;
    return TabSong(
      title: _titleWith(track.name, fallbackTitle),
      tempoBpm: tempoBpm,
      notes: assignPositionFingers(track.notes, instrument: instrument),
      instrument: instrument,
      bars: bars,
    );
  }

  /// The melody of [track] as a line for the bass. Any part will do: a
  /// lead guitar, a voice, a keyboard. Only its pitches and times are
  /// used, and nothing leaves this computer.
  TabSong toMelodyOnBass(
    ImportedTrack track, {
    required String fallbackTitle,
    required Register register,
  }) {
    return TabSong(
      // The two registers are two songs in the Library, each with its
      // own scores, so they need two names.
      title: _titleWith(
        register == Register.high
            ? '${track.name} on bass, high'
            : '${track.name} on bass',
        fallbackTitle,
      ),
      tempoBpm: tempoBpm,
      notes: assignPositionFingers(
        melodyOnBass(track.notes, register: register),
        instrument: Instrument.bass,
      ),
      instrument: Instrument.bass,
      bars: bars,
    );
  }

  /// The title on the practice screen. The part is added when it has a
  /// name that is not already the song title.
  String _titleWith(String part, String fallbackTitle) {
    final songTitle = title.isNotEmpty ? title : fallbackTitle;
    final showPart = part.isNotEmpty && part != songTitle;
    return showPart ? '$songTitle — $part' : songTitle;
  }
}

final _standardGuitar = Instrument.guitar.openStringMidi;

class ImportedTrack {
  ImportedTrack({
    required this.name,
    required this.notes,
    List<int>? tuning,
    this.placed = false,
  }) : tuning = tuning ?? _standardGuitar;

  final String name;
  final List<TabNote> notes;

  /// True when the file had pitches only and the strings and frets
  /// were chosen here.
  final bool placed;

  /// The pitch of each open string as the file has it, from the top line
  /// of the staff down. Empty for a part with no strings, such as a voice
  /// or a keyboard. A file that does not say is read as a guitar.
  final List<int> tuning;

  /// The instrument this part is written for. Null when the stage has no
  /// staff for it: five strings, seven, or none.
  ///
  /// The count alone is not enough, because a ukulele has four strings
  /// too. The part also has to be [isAsLowAs] the instrument.
  Instrument? get instrument {
    for (final instrument in Instrument.values) {
      final sameStrings = tuning.length == instrument.stringCount;
      if (sameStrings && isAsLowAs(instrument)) return instrument;
    }
    return null;
  }

  /// True when the lowest string sits within a fourth of [instrument]'s
  /// own. That lets in a part tuned down a step, and the low B of a
  /// five-string bass, and keeps a guitar apart from a bass.
  bool isAsLowAs(Instrument instrument) {
    if (tuning.isEmpty) return false;
    return (tuning.last - instrument.openStringMidi.last).abs() <= 5;
  }

  /// This part with strings and frets, or null when it already has
  /// them or does not fit a neck.
  ///
  /// A part that goes below the guitar's low E is a bass part, and any
  /// other is a guitar part. That one question settles the instrument,
  /// so a part is never offered on both. Every note then has to be on
  /// that neck at the pitch the file wrote. Nothing is moved an octave
  /// to make it fit: a part that does not fit was not written for it.
  ImportedTrack? _onItsNeck() {
    if (tuning.isNotEmpty) return null;
    // One string plays one note here, so a chord is its top note.
    final line = topLine(notes);
    final lowest = line.map((note) => note.midi).reduce(min);
    final instrument = lowest < Instrument.guitar.openStringMidi.last
        ? Instrument.bass
        : Instrument.guitar;
    final range = placedRange(instrument);
    final fits = line.every(
      (note) => note.midi >= range.lowest && note.midi <= range.highest,
    );
    if (!fits) return null;
    return ImportedTrack(
      name: name,
      tuning: instrument.openStringMidi,
      placed: true,
      notes: placeOnNeck([
        for (final note in line)
          (
            timeMs: note.timeMs,
            durationMs: note.durationMs,
            midi: note.midi,
            technique: null,
          ),
      ], instrument: instrument),
    );
  }
}

List<SongBar> _barsFromJson(Object? raw) {
  if (raw is! List) return const [];
  final bars = <SongBar>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final start = item['startMs'];
    final end = item['endMs'];
    final beats = item['beats'];
    if (start is! num || end is! num || end <= start) continue;
    bars.add(
      SongBar(
        startMs: start.round(),
        endMs: end.round(),
        beats: beats is num && beats > 0 ? beats.round() : 4,
      ),
    );
  }
  return bars;
}

List<TabNote> _notesFromJson(Object? raw) {
  if (raw is! List) return const [];
  final notes = <TabNote>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final note = Map<String, dynamic>.from(
      item.map((key, value) => MapEntry(key.toString(), value)),
    );
    final time = note['timeMs'];
    final duration = note['durationMs'];
    final string = note['string'];
    final fret = note['fret'];
    final midi = note['midi'];
    if (time is! num ||
        duration is! num ||
        string is! num ||
        fret is! num ||
        midi is! num) {
      continue;
    }
    final fretNumber = fret.round();
    notes.add(
      TabNote(
        timeMs: time.round(),
        string: string.round(),
        fret: fretNumber,
        durationMs: duration.round(),
        midi: midi.round(),
        // Open strings stay hollow. A fret number is not a finger.
        finger: fretNumber == 0 ? null : _fingerFromJson(note['finger']),
        technique: _techniqueFromJson(note['technique']),
      ),
    );
  }
  return notes;
}

/// A technique code from the file reader. A code this app does not know
/// is dropped rather than failing the whole file: the note still plays.
Technique? _techniqueFromJson(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  try {
    return techniqueFromCode(raw);
  } on FormatException {
    return null;
  }
}

FrettingFinger? _fingerFromJson(Object? raw) {
  if (raw is! num) return null;
  return switch (raw.round()) {
    1 => FrettingFinger.indexFinger,
    2 => FrettingFinger.middle,
    3 => FrettingFinger.ring,
    4 => FrettingFinger.pinky,
    _ => null,
  };
}
