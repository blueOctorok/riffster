import 'package:flutter/foundation.dart';
import 'package:riffster/account/account.dart';

/// A login that lives in memory, for widget tests. The code it accepts
/// is [code], and nothing is sent anywhere.
class FakeAccount extends ChangeNotifier implements Account {
  FakeAccount({String? email}) {
    // Set in the body so the call stays `email:`.
    _email = email;
  }

  static const code = '123456';

  String? _email;

  /// Every address a code was asked for, in order.
  final sentTo = <String>[];

  /// When set, the next request fails with this message.
  String? failWith;

  @override
  String? get email => _email;

  @override
  Future<void> sendCode(String email) async {
    _failIfAsked();
    sentTo.add(email);
  }

  @override
  Future<void> checkCode(String email, String code) async {
    _failIfAsked();
    if (code != FakeAccount.code) {
      throw const AccountException(
        'That code is wrong or has run out. Send a new one.',
      );
    }
    _email = email;
    notifyListeners();
  }

  @override
  Future<void> signOut() async {
    _email = null;
    notifyListeners();
  }

  @override
  Future<String?> token() async => _email == null ? null : 'token-for-$_email';

  void _failIfAsked() {
    final message = failWith;
    if (message == null) return;
    failWith = null;
    throw AccountException(message);
  }
}
