import 'package:flutter/material.dart';

import '../../music/bass_patterns.dart';
import '../../theme/riffster_theme.dart';
import '../practice/practice_chip.dart';

/// The bass's answer to the chord book: pick a chord, tap a pattern,
/// and a bar of it lands on the lane.
class BassPatternPicker extends StatefulWidget {
  const BassPatternPicker({super.key, required this.onPattern});

  /// A pattern was tapped, for the chord these two name.
  final void Function(BassPattern pattern, int pitchClass, bool minor)
  onPattern;

  @override
  State<BassPatternPicker> createState() => _BassPatternPickerState();
}

class _BassPatternPickerState extends State<BassPatternPicker> {
  /// E, the bass's lowest string.
  var _pitchClass = 4;
  var _minor = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RootChips(
          pitchClass: _pitchClass,
          onPitchClass: (note) => setState(() => _pitchClass = note),
        ),
        const SizedBox(height: 10),
        PracticeChips(
          children: [
            for (final minor in const [false, true])
              PracticeChip(
                key: Key(minor ? 'bass-minor' : 'bass-major'),
                label: minor ? 'Minor' : 'Major',
                selected: minor == _minor,
                onTap: () => setState(() => _minor = minor),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Text('ADD A BAR', style: RiffText.caption),
        const SizedBox(height: 6),
        PracticeChips(
          children: [
            for (final pattern in BassPattern.values)
              PracticeChip(
                key: Key('bass-pattern-${pattern.name}'),
                label: pattern.label,
                selected: false,
                onTap: () => widget.onPattern(pattern, _pitchClass, _minor),
              ),
          ],
        ),
      ],
    );
  }
}
