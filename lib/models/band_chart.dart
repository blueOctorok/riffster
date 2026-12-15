/// The groove the band plays: what the drums do, and how the bass and
/// the rhythm guitar sit on top of them.
enum BandFeel {
  rock(label: 'Rock'),
  shuffle(label: 'Shuffle'),
  funk(label: 'Funk'),
  reggae(label: 'Reggae'),
  soul(label: 'Soul'),
  swing(label: 'Swing'),
  disco(label: 'Disco'),
  gallop(label: 'Gallop'),
  latin(label: 'Latin'),
  ballad(label: 'Ballad'),
  punk(label: 'Punk'),
  hipHop(label: 'Hip-hop'),
  waltz(label: 'Waltz');

  const BandFeel({required this.label});

  final String label;
}

/// What a band needs to back a song: the feel, and the chords.
///
/// The band's notes are not stored. They are worked out from this each
/// time, so the same chart always gives the same band.
class BandChart {
  const BandChart({
    required this.feel,
    required this.chords,
    this.bassPlaysTheLine = false,
  });

  final BandFeel feel;

  /// The chords, a bar at a time, with `|` between bars: `Am | G | F | E`.
  ///
  /// Chords inside one bar share it evenly, so `G C` is half a bar each
  /// and `A5 B5 E5 E5` is a beat each. A bar of `-` is a bar the whole
  /// band sits out, which is how a pickup is left alone. A chart shorter
  /// than its song starts over.
  ///
  /// A chord is a root and one of: nothing (major), `m`, `5`, `7`, `m7`,
  /// `maj7`.
  final String chords;

  /// True when the song is a riff, and the bass plays that riff an
  /// octave under the guitar. False when the bass plays the chords'
  /// roots, which is what a melody wants under it.
  final bool bassPlaysTheLine;
}

/// [chords] written out for [count] bars, one entry a bar. A chart
/// shorter than that starts over, the way the band reads it.
///
/// Joining two songs needs this: the second song's chords have to start
/// where the first song ends, and not where its chart happens to stop.
List<String> chartBars(String chords, int count) {
  final bars = [for (final bar in chords.split('|')) bar.trim()];
  return [for (var bar = 0; bar < count; bar++) bars[bar % bars.length]];
}

/// The guitar part the player has taken. The band plays the other one.
enum BandSeat {
  rhythm(label: 'Rhythm'),
  lead(label: 'Lead');

  const BandSeat({required this.label});

  final String label;
}
