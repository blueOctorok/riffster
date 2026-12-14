import 'package:flutter/material.dart';

import '../../models/band_chart.dart';
import '../../theme/riffster_theme.dart';
import '../practice/practice_chip.dart';
import '../typing_guard.dart';

/// The band behind a built song: its feel, and the chords it plays.
///
/// Chord cards in the lane write the chart themselves, and it is shown
/// here to read. A lane of single notes has no chords to read, so the
/// chart is typed.
class BandRow extends StatefulWidget {
  const BandRow({
    super.key,
    required this.feel,
    required this.onFeel,
    required this.chords,
    required this.typed,
    required this.onChords,
    required this.problem,
  });

  /// Null when the song plays alone.
  final BandFeel? feel;
  final ValueChanged<BandFeel?> onFeel;
  final String chords;

  /// True when [chords] is the player's typing and not the cards'.
  final bool typed;
  final ValueChanged<String> onChords;

  /// Why the band cannot play the chart, or null when it can.
  final String? problem;

  @override
  State<BandRow> createState() => _BandRowState();
}

class _BandRowState extends State<BandRow> {
  late final _chords = TextEditingController(text: widget.chords);

  @override
  void didUpdateWidget(BandRow old) {
    super.didUpdateWidget(old);
    // Only when the chart came from somewhere other than this field:
    // a song opened from the Library, or a lane that was cleared.
    if (widget.typed && widget.chords != _chords.text) {
      _chords.text = widget.chords;
    }
  }

  @override
  void dispose() {
    _chords.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final problem = widget.problem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('BAND', style: RiffText.caption),
        const SizedBox(height: 6),
        PracticeChips(
          children: [
            PracticeChip(
              key: const Key('build-feel-none'),
              label: 'No band',
              selected: widget.feel == null,
              onTap: () => widget.onFeel(null),
            ),
            for (final feel in BandFeel.values)
              PracticeChip(
                key: Key('build-feel-${feel.name}'),
                label: feel.label,
                selected: feel == widget.feel,
                onTap: () => widget.onFeel(feel),
              ),
          ],
        ),
        if (widget.feel != null) ...[
          const SizedBox(height: 8),
          if (widget.typed)
            SizedBox(
              width: 480,
              child: TypingGuard(
                child: TextField(
                  key: const Key('build-chords'),
                  controller: _chords,
                  onChanged: widget.onChords,
                  style: RiffText.body,
                  decoration: const InputDecoration(
                    hintText: 'The chords, a bar at a time: Am | G | F | E',
                    isDense: true,
                  ),
                ),
              ),
            )
          else
            Text(
              widget.chords,
              key: const Key('build-chart'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: RiffText.body,
            ),
          if (problem != null) ...[
            const SizedBox(height: 4),
            Text(
              problem,
              key: const Key('build-chart-problem'),
              style: RiffText.label,
            ),
          ],
        ],
      ],
    );
  }
}
