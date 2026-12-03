import 'package:flutter/material.dart';

import '../../models/band_chart.dart';
import '../../theme/riffster_theme.dart';
import '../segment_switch.dart';

/// The band's two switches: whether it plays, and which guitar part is
/// yours. The band plays the other one.
class BandControls extends StatelessWidget {
  const BandControls({
    super.key,
    required this.on,
    required this.onChanged,
    required this.seat,
    required this.onSeat,
    this.silentBecause,
  });

  final bool on;
  final ValueChanged<bool> onChanged;

  /// Null when there is no part to choose, which is how it is on bass.
  final BandSeat? seat;
  final ValueChanged<BandSeat> onSeat;

  /// A few words on why the band cannot be heard right now, or null
  /// when it can. Shown only while the band is switched on, since that
  /// is when the silence needs explaining.
  final String? silentBecause;

  @override
  Widget build(BuildContext context) {
    final seat = this.seat;
    final silentBecause = this.silentBecause;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (on && silentBecause != null) ...[
          Text(silentBecause, style: RiffText.label),
          const SizedBox(width: 10),
        ],
        Tooltip(
          message: on ? 'Play without the band' : 'Play with the band',
          child: TextButton.icon(
            key: const Key('band'),
            onPressed: () => onChanged(!on),
            style: TextButton.styleFrom(
              foregroundColor: on ? RiffColors.onGold : RiffColors.quiet,
              backgroundColor: on ? RiffColors.gold : null,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            icon: const Icon(Icons.groups_rounded, size: 18),
            label: const Text('Band'),
          ),
        ),
        if (on && seat != null) ...[
          const SizedBox(width: 8),
          Tooltip(
            message: 'The guitar part you play. The band plays the other.',
            // The switch shares out whatever width it is given, so it
            // has to be given one.
            child: SizedBox(
              width: 150,
              child: SegmentSwitch<BandSeat>(
                choices: BandSeat.values,
                label: (seat) => seat.label,
                choiceKey: (seat) => Key('seat-${seat.name}'),
                selected: seat,
                onSelected: onSeat,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
