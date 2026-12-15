import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../account/account.dart';
import '../theme/riffster_theme.dart';
import 'room.dart';

/// Signs in, or shows who is signed in and lets them sign out.
Future<void> showAccountDialog(BuildContext context, Account account) {
  return showDialog<void>(
    context: context,
    builder: (context) => _AccountDialog(account: account),
  );
}

class _AccountDialog extends StatefulWidget {
  const _AccountDialog({required this.account});

  final Account account;

  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  final _email = TextEditingController();
  final _code = TextEditingController();

  /// The address a code was sent to. Null until one has been sent.
  String? _sentTo;
  var _busy = false;
  String? _problem;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  /// Runs one step of signing in, and shows what went wrong if it did.
  Future<void> _step(Future<void> Function() ask) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ask();
    } on AccountException catch (error) {
      if (mounted) setState(() => _problem = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() {
    final email = _email.text.trim();
    return _step(() async {
      await widget.account.sendCode(email);
      if (mounted) setState(() => _sentTo = email);
    });
  }

  Future<void> _checkCode() {
    return _step(() => widget.account.checkCode(_sentTo!, _code.text));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassPanel(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
        child: SizedBox(
          width: 400,
          // The account says when someone signs in or out, and the
          // dialog turns to the page for that.
          child: ListenableBuilder(
            listenable: widget.account,
            builder: (context, _) {
              final signedIn = widget.account.email;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: signedIn != null
                    ? _signedIn(signedIn)
                    : _sentTo == null
                    ? _askEmail()
                    : _askCode(_sentTo!),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _askEmail() {
    return [
      const Text('Sign in', style: RiffText.title),
      const SizedBox(height: 6),
      const Text(
        'Your songs are kept with your account, so they are still here '
        'after a reinstall. No password: we email you a code.',
        style: RiffText.label,
      ),
      const SizedBox(height: 14),
      TextField(
        key: const Key('account-email'),
        controller: _email,
        autofocus: true,
        keyboardType: TextInputType.emailAddress,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _canSend ? _sendCode() : null,
        style: RiffText.body,
        decoration: const InputDecoration(labelText: 'Email', isDense: true),
      ),
      ..._problemLine(),
      const SizedBox(height: 14),
      _buttons(
        FilledButton(
          key: const Key('account-send'),
          onPressed: _canSend ? _sendCode : null,
          child: Text(_busy ? 'Sending…' : 'Send code'),
        ),
      ),
    ];
  }

  bool get _canSend => !_busy && _email.text.contains('@');

  List<Widget> _askCode(String sentTo) {
    return [
      const Text('Enter the code', style: RiffText.title),
      const SizedBox(height: 6),
      Text('We sent six digits to $sentTo.', style: RiffText.label),
      const SizedBox(height: 14),
      TextField(
        key: const Key('account-code'),
        controller: _code,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _canCheck ? _checkCode() : null,
        style: RiffText.body,
        decoration: const InputDecoration(labelText: 'Code', isDense: true),
      ),
      ..._problemLine(),
      const SizedBox(height: 14),
      _buttons(
        FilledButton(
          key: const Key('account-check'),
          onPressed: _canCheck ? _checkCode : null,
          child: Text(_busy ? 'Checking…' : 'Sign in'),
        ),
        other: TextButton(
          key: const Key('account-other-email'),
          onPressed: _busy
              ? null
              : () => setState(() {
                  _sentTo = null;
                  _problem = null;
                  _code.clear();
                }),
          child: const Text('Use another email'),
        ),
      ),
    ];
  }

  bool get _canCheck => !_busy && _code.text.length == 6;

  List<Widget> _signedIn(String email) {
    return [
      const Text('Your account', style: RiffText.title),
      const SizedBox(height: 6),
      Text(
        'Signed in as $email. Songs you build, open, or create are kept '
        'with this account.',
        key: const Key('account-signed-in'),
        style: RiffText.label,
      ),
      ..._problemLine(),
      const SizedBox(height: 14),
      _buttons(
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
        other: TextButton(
          key: const Key('account-sign-out'),
          onPressed: _busy ? null : () => _step(widget.account.signOut),
          child: const Text('Sign out'),
        ),
      ),
    ];
  }

  List<Widget> _problemLine() {
    final problem = _problem;
    if (problem == null) return const [];
    return [
      const SizedBox(height: 10),
      Text(
        problem,
        key: const Key('account-problem'),
        style: RiffText.label.copyWith(color: RiffColors.miss),
      ),
    ];
  }

  /// The row at the foot of each page: [other] on the left when there
  /// is one, Cancel where there is not, and the main button last.
  Widget _buttons(Widget main, {Widget? other}) {
    return Row(
      children: [
        other ??
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
        const Spacer(),
        main,
      ],
    );
  }
}
