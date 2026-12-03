import 'package:flutter/material.dart';

import '../../audio/pitch.dart';
import '../../music/find_note.dart';
import '../../theme/riffster_theme.dart';
import '../segment_switch.dart';

/// The named note, and whether the octave counts.
class FindNoteView extends StatelessWidget {
  const FindNoteView({super.key, required this.session});

  final FindNote session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final exact = session.exact;
        final heard = session.heard;
        final status = session.gotIt
            ? 'Got it. ${session.found} found.'
            : heard == null
            ? (exact ? 'The octave counts.' : 'Any string, any octave.')
            : 'Heard ${pitchName(heard)}.';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              exact
                  ? 'Play this exact note.'
                  : 'Play this note anywhere on the neck.',
              style: RiffText.body.copyWith(color: RiffColors.quiet),
            ),
            const SizedBox(height: 28),
            Text(
              findNoteName(session.asked, exact: exact),
              key: const Key('find-asked'),
              style: RiffText.title.copyWith(fontSize: 96),
            ),
            const SizedBox(height: 12),
            Text(
              status,
              key: const Key('find-status'),
              style: RiffText.body.copyWith(
                color: session.gotIt
                    ? RiffColors.hit
                    : heard == null
                    ? RiffColors.quiet
                    : RiffColors.miss,
              ),
            ),
            const SizedBox(height: 28),
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 280,
                child: SegmentSwitch<bool>(
                  choices: const [false, true],
                  label: (exact) => exact ? 'This octave' : 'Anywhere',
                  choiceKey: (exact) =>
                      Key(exact ? 'find-exact' : 'find-anywhere'),
                  selected: exact,
                  onSelected: session.setExact,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
