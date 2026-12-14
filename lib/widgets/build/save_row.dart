import 'package:flutter/material.dart';

import '../../theme/riffster_theme.dart';
import '../typing_guard.dart';

/// The song's name, and the button that keeps it in the Library.
///
/// [actions] sit after Save: whatever else can be done with the lane.
class SaveRow extends StatefulWidget {
  const SaveRow({
    super.key,
    required this.name,
    required this.onName,
    required this.onSave,
    required this.saved,
    this.actions = const [],
  });

  final String name;
  final ValueChanged<String> onName;

  /// Null while there is nothing to keep: no name, or an empty lane.
  final VoidCallback? onSave;

  /// True when the lane as it stands is already in the Library.
  final bool saved;
  final List<Widget> actions;

  @override
  State<SaveRow> createState() => _SaveRowState();
}

class _SaveRowState extends State<SaveRow> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void didUpdateWidget(SaveRow old) {
    super.didUpdateWidget(old);
    // The name changed somewhere else: a song was opened from the
    // Library, or the lane was cleared. Typing never gets here, because
    // then the field already holds the new name.
    if (widget.name != _name.text) _name.text = widget.name;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 280,
          child: TypingGuard(
            child: TextField(
              key: const Key('build-name'),
              controller: _name,
              onChanged: widget.onName,
              style: RiffText.body,
              decoration: const InputDecoration(
                hintText: 'Name this song to keep it',
                isDense: true,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: const Key('build-save'),
          onPressed: widget.saved ? null : widget.onSave,
          child: Text(widget.saved ? 'Saved' : 'Save'),
        ),
        for (final action in widget.actions) ...[
          const SizedBox(width: 8),
          action,
        ],
      ],
    );
  }
}
