import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/instrument.dart';
import '../models/tab_song.dart';
import '../widgets/part_picker.dart';
import '../widgets/paste_tab_dialog.dart';
import 'guitar_pro_reader.dart';
import 'imported_score.dart';
import 'part_choices.dart';

const guitarProExtensions = ['gp', 'gp3', 'gp4', 'gp5', 'gpx'];

/// MusicXML, as a notation program exports it. `.mxl` is the same file
/// zipped. All three were read through the reader before being offered:
/// see `tool/check_reader.cjs`.
const musicXmlExtensions = ['musicxml', 'xml', 'mxl'];

/// A tab saved as plain text.
const textTabExtensions = ['txt', 'tab'];

/// Asks for a tab file and returns the part the player chose, as a
/// song for [playing].
///
/// A Guitar Pro or MusicXML file goes to the reader. A text file is
/// shown in the paste dialog first, because its tempo and its rhythm
/// are the player's to settle. A cancelled dialog returns null, and the
/// song on the stage stays.
Future<TabSong?> openTabFile(
  BuildContext context,
  GuitarProReader reader, {
  required Instrument playing,
}) async {
  final files = await FilePicker.pickFiles(
    dialogTitle: 'Open a tab file',
    type: FileType.custom,
    allowedExtensions: [
      ...guitarProExtensions,
      ...musicXmlExtensions,
      ...textTabExtensions,
    ],
  );
  if (files.isEmpty) return null;

  final picked = files.first;
  final path = picked.path;
  if (path == null) return null;
  final name = picked.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
  final extension = picked.extension?.toLowerCase();
  final bytes = await File(path).readAsBytes();

  if (textTabExtensions.contains(extension)) {
    if (!context.mounted) return null;
    return showPasteTab(
      context,
      playing: playing,
      // A text file from an old site is often not UTF-8. A letter that
      // does not read becomes a mark, and the tab lines are plain
      // ASCII either way.
      text: utf8.decode(bytes, allowMalformed: true),
      name: name,
    );
  }

  final read = await reader.read(bytes);
  final score = musicXmlExtensions.contains(extension)
      ? read.withNotationOnTheNeck()
      : read;
  if (score.tracks.isEmpty) {
    throw const FormatException('That file has no notes to play.');
  }

  if (!context.mounted) return null;
  return choosePart(context, score, playing: playing, fallbackTitle: name);
}

/// Turns one part of [score] into a song for [playing].
///
/// The picker is skipped only when there is nothing to decide: a file
/// with one part, written for the instrument in hand.
Future<TabSong?> choosePart(
  BuildContext context,
  ImportedScore score, {
  required Instrument playing,
  required String fallbackTitle,
}) async {
  final choices = partChoicesFor(playing, score.tracks);
  final nothingToDecide =
      choices.length == 1 && choices.single.use == PartUse.written;
  final picked = nothingToDecide
      ? (track: choices.single.track, melody: null)
      : await showPartPicker(context, playing: playing, choices: choices);
  if (picked == null) return null;

  final register = picked.melody;
  return register == null
      ? score.toSong(picked.track, fallbackTitle: fallbackTitle)
      : score.toMelodyOnBass(
          picked.track,
          fallbackTitle: fallbackTitle,
          register: register,
        );
}
