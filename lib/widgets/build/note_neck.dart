import 'package:flutter/material.dart';

import '../../models/instrument.dart';
import '../../theme/riffster_theme.dart';

/// A neck you click. Frets run from the nut, and the lowest string is
/// the bottom row, the way the guitar sits.
class NoteNeck extends StatelessWidget {
  const NoteNeck({super.key, required this.instrument, required this.onFret});

  final Instrument instrument;
  final void Function(int string, int fret) onFret;

  /// Far enough for the lessons, and for a note dropped by hand.
  static const frets = 12;

  @override
  Widget build(BuildContext context) {
    final names = instrument.stringNames;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('NECK', style: RiffText.caption),
        const SizedBox(height: 6),
        for (var row = names.length - 1; row >= 0; row--)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  child: Text(names[row], style: RiffText.label),
                ),
                for (var fret = 0; fret <= frets; fret++)
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: _Fret(
                      key: Key('neck-${row + 1}-$fret'),
                      label: '$fret',
                      onTap: () => onFret(row + 1, fret),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Fret extends StatelessWidget {
  const _Fret({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: RiffColors.cream,
        backgroundColor: RiffColors.panel,
        minimumSize: const Size(28, 26),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      ),
      child: Text(label, style: RiffText.label.copyWith(fontSize: 11)),
    );
  }
}
