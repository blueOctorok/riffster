import '../models/instrument.dart';
import '../models/tab_song.dart';

/// A song belongs to one instrument, and is only played on it.
///
/// Null when [song] is for [playing]. Otherwise the line that says
/// which instrument it is for. A bass line read off a guitar staff is
/// the wrong notes on the wrong strings, so the song is not opened at
/// all.
///
/// Every door a song comes through already sorts by instrument: the
/// part picker, the text tab reader, the Library, Build, and Create.
/// The stage asks this as well, so a door added later cannot forget.
String? notForThisInstrument(TabSong song, {required Instrument playing}) {
  if (song.instrument == playing) return null;
  final written = song.instrument.label;
  return 'A ${written.toLowerCase()} song · switch to $written to play it';
}
