import 'package:flutter/material.dart';

import '../../music/drill_line.dart';
import '../../music/technique_line.dart';
import '../../theme/riffster_theme.dart';
import 'practice_chip.dart';

/// The techniques to mix, and how hard the line is. No key: each
/// lesson is one shape up the neck, the way the scales are.
class TechniqueChoices extends StatelessWidget {
  const TechniqueChoices({
    super.key,
    required this.kinds,
    required this.level,
    required this.onToggle,
    required this.onLevel,
  });

  final Set<TechniqueKind> kinds;
  final DrillLevel level;
  final ValueChanged<TechniqueKind> onToggle;
  final ValueChanged<DrillLevel> onLevel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'One technique, or several mixed a bar at a time. About a minute, up the neck and back.',
          style: RiffText.label,
        ),
        const SizedBox(height: 12),
        const Text('TECHNIQUE', style: RiffText.caption),
        const SizedBox(height: 6),
        PracticeChips(
          children: [
            for (final kind in TechniqueKind.values)
              PracticeChip(
                key: Key('technique-${kind.name}'),
                label: kind.label,
                selected: kinds.contains(kind),
                onTap: () => onToggle(kind),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('LEVEL', style: RiffText.caption),
        const SizedBox(height: 6),
        PracticeChips(
          children: [
            for (final choice in DrillLevel.values)
              PracticeChip(
                key: Key('technique-level-${choice.name}'),
                label: choice.label,
                selected: choice == level,
                onTap: () => onLevel(choice),
              ),
          ],
        ),
      ],
    );
  }
}
