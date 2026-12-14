import 'package:flutter/material.dart';

import '../../models/instrument.dart';
import '../../music/bass_patterns.dart';
import '../../music/chord_catalog.dart';
import '../../music/chord_lane.dart';
import '../../music/lane_draft.dart';
import '../../music/lane_marks.dart';
import '../../theme/riffster_theme.dart';
import '../chord_lane_bar.dart';
import '../chord_palette.dart';
import '../chord_picker.dart';
import '../practice/practice_chip.dart';
import '../segment_switch.dart';
import 'band_row.dart';
import 'bass_pattern_picker.dart';
import 'note_neck.dart';
import 'save_row.dart';

/// Everything above the stage in Build: the name, what to drop, the
/// tempo and the bar, the band, and the lane itself.
///
/// It holds no state of its own. [draft] is the song being built, and
/// whoever owns it rebuilds this when it changes.
class BuildPanel extends StatelessWidget {
  const BuildPanel({
    super.key,
    required this.draft,
    required this.saved,
    required this.onSave,
    this.actions = const [],
  });

  final LaneDraft draft;

  /// True when the lane as it stands is already in the Library.
  final bool saved;
  final VoidCallback onSave;

  /// Buttons beside Save.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final onBass = draft.instrument == Instrument.bass;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SaveRow(
          name: draft.name,
          onName: (name) => draft.name = name,
          onSave: draft.canSave ? onSave : null,
          saved: saved,
          actions: actions,
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: 220,
          child: SegmentSwitch<bool>(
            choices: const [false, true],
            // A bass has no chord book. Its ready-made pieces are
            // one-bar patterns.
            label: (notes) => notes
                ? 'Notes'
                : onBass
                ? 'Patterns'
                : 'Chords',
            choiceKey: (notes) => Key(notes ? 'build-notes' : 'build-chords'),
            selected: draft.showsNotes,
            onSelected: (notes) => draft.showsNotes = notes,
          ),
        ),
        const SizedBox(height: 10),
        if (draft.showsNotes)
          ..._notePage()
        else if (onBass)
          BassPatternPicker(
            onPattern: (pattern, pitchClass, minor) => draft.addNotes(
              bassPatternBar(
                pattern,
                pitchClass: pitchClass,
                minor: minor,
                tempoBpm: draft.tempoBpm,
                beatsPerBar: draft.beatsPerBar,
              ),
            ),
          )
        else
          ..._chordPage(),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text('TEMPO', style: RiffText.caption),
            const SizedBox(width: 8),
            for (final tempo in LaneDraft.tempos)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PracticeChip(
                  key: Key('lane-tempo-$tempo'),
                  label: '$tempo',
                  selected: tempo == draft.tempoBpm,
                  onTap: () => draft.tempoBpm = tempo,
                ),
              ),
            const SizedBox(width: 14),
            const Text('BEATS IN A BAR', style: RiffText.caption),
            const SizedBox(width: 8),
            for (final beats in const [3, 4])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PracticeChip(
                  key: Key('lane-beats-$beats'),
                  label: '$beats',
                  selected: beats == draft.beatsPerBar,
                  onTap: () => draft.beatsPerBar = beats,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        BandRow(
          feel: draft.feel,
          onFeel: (feel) => draft.feel = feel,
          chords: draft.chords,
          typed: !draft.hasChordCards,
          onChords: (chords) => draft.typedChords = chords,
          problem: draft.chartProblem,
        ),
        const SizedBox(height: 10),
        ChordLaneBar(
          lane: draft.pieces,
          selected: draft.selected,
          emptyHint: onBass ? 'Tap a pattern or a fret' : 'Drop a chord here',
          onSelect: draft.select,
          onDrop: draft.drop,
          onDuration: draft.setDuration,
          onRemove: draft.remove,
        ),
        ..._techniqueChips(),
        const SizedBox(height: 14),
      ],
    );
  }

  List<Widget> _chordPage() {
    return [
      ChordPicker(
        group: draft.group,
        section: draft.section,
        onGroup: draft.showGroup,
        onSection: (section) => draft.section = section,
      ),
      const SizedBox(height: 8),
      const Text(
        'X muted · O open · 1 index, 2 middle, 3 ring, 4 pinky',
        style: RiffText.label,
      ),
      const SizedBox(height: 8),
      ChordPalette(
        blocks: blocksIn(
          draft.group,
          activeSection(draft.group, draft.section),
        ),
      ),
    ];
  }

  List<Widget> _notePage() {
    return [
      NoteNeck(instrument: draft.instrument, onFret: draft.addNote),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final value in LaneValue.values)
            PracticeChip(
              key: Key('lane-value-${value.name}'),
              label: value.label,
              selected: value == draft.value,
              onTap: () => draft.value = value,
            ),
          PracticeChip(
            key: const Key('lane-rest'),
            label: 'Rest',
            selected: false,
            onTap: draft.addRest,
          ),
        ],
      ),
    ];
  }

  /// The techniques the selected note can take. Nothing for a chord, a
  /// rest, or no selection.
  List<Widget> _techniqueChips() {
    final selected = draft.selected;
    if (selected == null || selected >= draft.pieces.length) return const [];
    final current = draft.pieces[selected];
    if (current is! LaneNote) return const [];
    final offers = chipsForLane(draft.pieces, selected);
    return [
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          PracticeChip(
            key: const Key('lane-plain'),
            label: 'Plain',
            selected: current.technique == null,
            onTap: () => draft.setTechnique(null),
          ),
          for (final chip in LaneChip.values)
            if (offers.contains(chip))
              PracticeChip(
                key: Key('lane-chip-${chip.name}'),
                label: chip.label,
                selected: current.technique == techniqueOfChip(chip),
                onTap: () => draft.setTechnique(techniqueOfChip(chip)),
              ),
        ],
      ),
    ];
  }
}
