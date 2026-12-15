import 'package:flutter/material.dart';

import '../../music/chord_course.dart';
import '../../theme/riffster_theme.dart';
import 'practice_chip.dart';

/// The chord course: one chip for each step, in the order they are
/// taught. The last chip is a change made of grips from earlier ones.
class ChordChoices extends StatelessWidget {
  const ChordChoices({super.key, required this.step, required this.onStep});

  /// Which step of [chordCourse] is on the stage.
  final int step;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'One grip at a time, easiest first, then a change that uses four of them. Loop it until the fingers land together.',
          style: RiffText.label,
        ),
        const SizedBox(height: 12),
        const Text('CHORD', style: RiffText.caption),
        const SizedBox(height: 6),
        PracticeChips(
          children: [
            for (final (index, song) in chordCourse.indexed)
              PracticeChip(
                key: Key('chord-step-$index'),
                label: song.title,
                selected: index == step,
                onTap: () => onStep(index),
              ),
          ],
        ),
      ],
    );
  }
}
