import 'package:flutter/material.dart';

/// The Open button on Songs, and the two ways to bring a tab in.
///
/// The button is the same size it was when it opened a file directly,
/// so the heading row beside it does not move.
class OpenMenu extends StatelessWidget {
  const OpenMenu({
    super.key,
    required this.opening,
    required this.onTabFile,
    required this.onPasteTab,
  });

  /// True while a file is being read. The button waits.
  final bool opening;
  final VoidCallback onTabFile;
  final VoidCallback onPasteTab;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          key: const Key('open-tab-file'),
          onPressed: onTabFile,
          child: const Text('Tab file'),
        ),
        MenuItemButton(
          key: const Key('open-paste-tab'),
          onPressed: onPasteTab,
          child: const Text('Paste a tab'),
        ),
      ],
      builder: (context, menu, _) => OutlinedButton(
        key: const Key('open-menu'),
        onPressed: opening
            ? null
            : () => menu.isOpen ? menu.close() : menu.open(),
        child: Text(opening ? 'Opening…' : 'Open'),
      ),
    );
  }
}
