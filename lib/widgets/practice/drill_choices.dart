import 'package:flutter/material.dart';

import '../../models/instrument.dart';
import '../../music/drill_line.dart';
import '../../theme/riffster_theme.dart';
import '../segment_switch.dart';
import 'practice_chip.dart';

/// What Practice can put in front of the player. The stage holds one
/// of them.
enum PracticePage {
  scales(label: 'Scales'),
  chords(label: 'Chords'),
  drills(label: 'Drills'),
  techniques(label: 'Techniques'),
  find(label: 'Find');

  const PracticePage({required this.label});

  final String label;

  /// The pages [instrument] has. The chord course is guitar grips, so
  /// a bass does not get that page.
  static List<PracticePage> pagesFor(Instrument instrument) {
    return [
      for (final page in values)
        if (page != chords || instrument == Instrument.guitar) page,
    ];
  }
}

/// The pages, kept narrow so the switch does not span the stage.
class PracticePageSwitch extends StatelessWidget {
  const PracticePageSwitch({
    super.key,
    required this.pages,
    required this.page,
    required this.onPage,
  });

  final List<PracticePage> pages;
  final PracticePage page;
  final ValueChanged<PracticePage> onPage;

  /// Room for the longest word, "Techniques".
  static const _pageWidth = 130.0;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: _pageWidth * pages.length,
        child: SegmentSwitch<PracticePage>(
          choices: pages,
          label: (page) => page.label,
          choiceKey: (page) => Key('practice-${page.name}'),
          selected: page,
          onSelected: onPage,
        ),
      ),
    );
  }
}

/// The drill, and the knobs that shape it: length, note value, difficulty.
///
/// The root row is the key. It is the same row the scales use.
class DrillChoices extends StatelessWidget {
  const DrillChoices({
    super.key,
    required this.pitchClass,
    required this.kind,
    required this.bars,
    required this.value,
    required this.level,
    required this.onPitchClass,
    required this.onKind,
    required this.onBars,
    required this.onValue,
    required this.onLevel,
  });

  final int pitchClass;
  final DrillKind kind;
  final DrillBars bars;
  final NoteValue value;
  final DrillLevel level;
  final ValueChanged<int> onPitchClass;
  final ValueChanged<DrillKind> onKind;
  final ValueChanged<DrillBars> onBars;
  final ValueChanged<NoteValue> onValue;
  final ValueChanged<DrillLevel> onLevel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RootChips(pitchClass: pitchClass, onPitchClass: onPitchClass),
        const SizedBox(height: 12),
        _row('DRILL', [
          for (final drill in DrillKind.values)
            PracticeChip(
              key: Key('drill-${drill.name}'),
              label: drill.label,
              selected: drill == kind,
              onTap: () => onKind(drill),
            ),
        ]),
        _row('LENGTH', [
          for (final choice in DrillBars.values)
            PracticeChip(
              key: Key('bars-${choice.bars}'),
              label: choice.label,
              selected: choice == bars,
              onTap: () => onBars(choice),
            ),
        ]),
        _row('NOTE', [
          for (final choice in NoteValue.values)
            PracticeChip(
              key: Key('value-${choice.name}'),
              label: choice.label,
              selected: choice == value,
              onTap: () => onValue(choice),
            ),
        ]),
        _row('LEVEL', [
          for (final choice in DrillLevel.values)
            PracticeChip(
              key: Key('level-${choice.name}'),
              label: choice.label,
              selected: choice == level,
              onTap: () => onLevel(choice),
            ),
        ]),
      ],
    );
  }

  Widget _row(String caption, List<Widget> chips) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(caption, style: RiffText.caption),
        const SizedBox(height: 6),
        PracticeChips(children: chips),
        const SizedBox(height: 12),
      ],
    );
  }
}
