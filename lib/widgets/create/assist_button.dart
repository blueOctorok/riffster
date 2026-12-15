import 'package:flutter/material.dart';

import '../../music/song_assist.dart';

/// A button for one thing the AI can do with a song. When it cannot
/// be done, the button is dim and hovering over it says why.
class AssistButton extends StatelessWidget {
  const AssistButton({
    super.key,
    required this.assist,
    required this.blocked,
    required this.onPressed,
  });

  final SongAssist assist;

  /// Why this cannot be pressed, or null when it can.
  final String? blocked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final blocked = this.blocked;
    return Tooltip(
      key: Key('assist-${assist.name}-why'),
      // An empty message shows no tooltip at all.
      message: blocked ?? '',
      child: OutlinedButton(
        key: Key('assist-${assist.name}'),
        onPressed: blocked == null ? onPressed : null,
        child: Text(assist.label),
      ),
    );
  }
}
