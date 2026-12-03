import 'package:flutter_test/flutter_test.dart';
import 'package:riffster/data/demo_song.dart';
import 'package:riffster/data/originals.dart';
import 'package:riffster/models/band_chart.dart';
import 'package:riffster/models/instrument.dart';
import 'package:riffster/models/tab_song.dart';
import 'package:riffster/music/band.dart';
import 'package:riffster/music/drill_line.dart';
import 'package:riffster/music/scale_line.dart';

/// One of the songs that ship, by its title, as a guitar plays it.
TabSong _shipped(String title, {Instrument instrument = Instrument.guitar}) {
  return builtInSongs
      .firstWhere(
        (item) =>
            item.song.title == title && item.song.instrument == instrument,
      )
      .song;
}

/// The same notes and chords in another feel, with the bass on the
/// chords.
TabSong _onChords(TabSong song, BandFeel feel) {
  return TabSong(
    title: song.title,
    tempoBpm: song.tempoBpm,
    notes: song.notes,
    instrument: song.instrument,
    bars: song.bars,
    band: BandChart(feel: feel, chords: song.band!.chords),
  );
}

Set<BandVoice> _voices(List<BandNote> band) => {
  for (final note in band) note.voice,
};

void main() {
  final lowRoad = _shipped('Low Road');

  test('everything that ships has a band, in time order', () {
    final songs = [
      for (final item in builtInSongs) item.song,
      for (final instrument in Instrument.values) ...[
        warmUpFor(instrument),
        practiceLine(
          instrument: instrument,
          pitchClass: 3,
          kind: LineKind.blues,
        ),
        practiceDrill(
          instrument: instrument,
          pitchClass: 10,
          kind: DrillKind.fingerWarmup,
        ),
      ],
    ];
    for (final song in songs) {
      final band = bandFor(song, seat: BandSeat.rhythm);
      expect(band, isNotEmpty, reason: song.title);
      for (var i = 1; i < band.length; i++) {
        expect(
          band[i].timeMs,
          greaterThanOrEqualTo(band[i - 1].timeMs),
          reason: song.title,
        );
      }
      expect(band.first.timeMs, greaterThanOrEqualTo(0), reason: song.title);
      expect(
        band.last.timeMs,
        lessThan(song.bars.last.endMs),
        reason: song.title,
      );
    }
  });

  test('a song with no chart has no band', () {
    final song = const TabSong(
      title: 'From a file',
      tempoBpm: 100,
      notes: [],
    ).withCommonTimeBars();
    expect(bandFor(song, seat: BandSeat.rhythm), isEmpty);
  });

  test('the band leaves out the part the player has', () {
    expect(_voices(bandFor(lowRoad, seat: BandSeat.rhythm)), {
      BandVoice.kick,
      BandVoice.snare,
      BandVoice.hat,
      BandVoice.bass,
      BandVoice.lead,
    });
    expect(_voices(bandFor(lowRoad, seat: BandSeat.lead)), {
      BandVoice.kick,
      BandVoice.snare,
      BandVoice.hat,
      BandVoice.bass,
      BandVoice.rhythm,
    });

    // A bass player hears both guitars, whichever seat is saved.
    final onBass = _shipped('Low Road', instrument: Instrument.bass);
    expect(_voices(bandFor(onBass, seat: BandSeat.rhythm)), {
      BandVoice.kick,
      BandVoice.snare,
      BandVoice.hat,
      BandVoice.rhythm,
      BandVoice.lead,
    });
  });

  test('under a riff the bass plays the riff, an octave down', () {
    final bass = bandFor(
      lowRoad,
      seat: BandSeat.rhythm,
    ).where((note) => note.voice == BandVoice.bass);
    expect(
      [for (final note in bass) (note.timeMs.round(), note.midi)],
      [for (final note in lowRoad.notes) (note.timeMs, note.midi - 12)],
    );
  });

  test('under a melody the bass plays the roots of the chords', () {
    // D | Bm | G | A.
    final song = _onChords(_shipped('Lamplight'), BandFeel.punk);
    final bass = bandFor(
      song,
      seat: BandSeat.rhythm,
    ).where((note) => note.voice == BandVoice.bass);
    final rootOfBar = [
      for (final bar in song.bars)
        bass.firstWhere((note) => note.timeMs >= bar.startMs).midi % 12,
    ];
    expect(rootOfBar, [2, 11, 7, 9]);
    // The bottom octave of a bass.
    for (final note in bass) {
      expect(note.midi, inInclusiveRange(28, 39));
    }
  });

  test('a rock beat has the snare on two and four', () {
    final bar = lowRoad.bars.first;
    final beatMs = (bar.endMs - bar.startMs) / 4;
    final snareBeats = [
      for (final note in bandFor(lowRoad, seat: BandSeat.rhythm))
        if (note.voice == BandVoice.snare && note.timeMs < bar.endMs)
          note.timeMs / beatMs,
    ];
    // Beats count from zero here, so two and four are 1 and 3.
    expect(snareBeats, [closeTo(1, 0.001), closeTo(3, 0.001)]);
  });

  test('a pickup bar is left to the player', () {
    final grace = _shipped('Amazing Grace');
    final band = bandFor(grace, seat: BandSeat.lead);
    expect(band.first.timeMs, grace.bars[1].startMs);
  });

  test('the band holds the chord of the scale being practised', () {
    final line = practiceLine(
      instrument: Instrument.guitar,
      pitchClass: 9,
      kind: LineKind.minorPentatonic,
    );
    final band = bandFor(line, seat: BandSeat.lead);
    // A minor is A, C, and E.
    expect(
      {
        for (final note in band)
          if (note.voice == BandVoice.rhythm) note.midi % 12,
      },
      {9, 0, 4},
    );
    // The bass stays on the low A.
    expect(
      {
        for (final note in band)
          if (note.voice == BandVoice.bass) note.midi,
      },
      {33},
    );
  });

  test('the lead answers in the last two beats of every fourth bar', () {
    final ode = _shipped('Ode to Joy');
    final lead = [
      for (final note in bandFor(ode, seat: BandSeat.rhythm))
        if (note.voice == BandVoice.lead) note,
    ];
    // Sixteen bars, and four notes at the end of each fourth one.
    expect(lead, hasLength(16));
    for (final note in lead) {
      final bar = ode.bars.indexWhere(
        (bar) => note.timeMs >= bar.startMs && note.timeMs < bar.endMs,
      );
      expect(bar % 4, 3);
      final halfway = (ode.bars[bar].startMs + ode.bars[bar].endMs) / 2;
      expect(note.timeMs, greaterThanOrEqualTo(halfway));
      // From the E above middle C up, clear of the rhythm part.
      expect(note.midi, inInclusiveRange(64, 87));
    }
  });

  // A chart is typed by hand, and a wrong chord is heard as a wrong
  // band. A tune mostly lands on the notes of the chord under it, so a
  // bar where it mostly does not is a typing mistake.
  test('every chart agrees with the tune it sits under', () {
    for (final item in builtInSongs) {
      // Punk strums on every half beat, so there is always a chord
      // sounding to hold a note of the tune against.
      final song = _onChords(item.song, BandFeel.punk);
      final strums = [
        for (final note in bandFor(song, seat: BandSeat.lead))
          if (note.voice == BandVoice.rhythm) note,
      ];
      for (final bar in song.bars) {
        var fitsMs = 0;
        var allMs = 0;
        for (final note in song.notes) {
          if (note.timeMs < bar.startMs || note.timeMs >= bar.endMs) continue;
          final chord = _strumUnder(strums, note.timeMs);
          if (chord.isEmpty) continue;
          allMs += note.durationMs;
          if (chord.contains(note.midi % 12)) fitsMs += note.durationMs;
        }
        expect(
          fitsMs * 2,
          greaterThanOrEqualTo(allMs),
          reason: '${song.title}, the bar at ${bar.startMs} ms',
        );
      }
    }
  });

  test('a chord the band does not know is caught', () {
    final song = TabSong(
      title: 'Typo',
      tempoBpm: 100,
      notes: lowRoad.notes,
      bars: lowRoad.bars,
      band: const BandChart(feel: BandFeel.rock, chords: 'Esus9'),
    );
    expect(() => bandFor(song, seat: BandSeat.rhythm), throwsFormatException);
  });
}

/// Which of the twelve notes the latest strum at or before [timeMs]
/// holds. Empty before the first strum.
Set<int> _strumUnder(List<BandNote> strums, int timeMs) {
  final chord = <int>{};
  double? strumMs;
  for (final strum in strums.reversed) {
    // One strum is a few notes a few milliseconds apart, so the strum
    // that starts with the tune's note is still arriving just after it.
    if (strum.timeMs > timeMs + 40) continue;
    strumMs ??= strum.timeMs;
    // Anything further back than that belongs to the strum before.
    if (strumMs - strum.timeMs > 50) break;
    chord.add(strum.midi % 12);
  }
  return chord;
}
