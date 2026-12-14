import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps what is typed into a text field from also driving the stage.
///
/// Space plays, R restarts, L loops. Those are caught by the shell,
/// above every page, and a key that is caught never reaches the text
/// field. So a name could not hold a space or an R.
///
/// A key travels from the field up through its parents. This sits
/// between the two and answers "nobody else gets this one" for a key
/// that types a character. That answer is not "I handled it", so
/// Windows still gives the character to the field. Tab, Enter, and
/// Escape go on up, because moving between fields is not typing.
class TypingGuard extends StatelessWidget {
  const TypingGuard({super.key, required this.child});

  final Widget child;

  static final _passedOn = {
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.escape,
  };

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        final types = event.character != null;
        return types && !_passedOn.contains(event.logicalKey)
            ? KeyEventResult.skipRemainingHandlers
            : KeyEventResult.ignored;
      },
      child: child,
    );
  }
}
