import 'package:flutter/foundation.dart';

/// The player's login.
///
/// Signing in is an email address and a six-digit code sent to it.
/// There is no password. The screens only know this small shape, so a
/// test can hand them one that never touches the network.
///
/// It is a [Listenable]: it tells its listeners when someone signs in
/// or out, and the rail redraws.
abstract class Account implements Listenable {
  /// The address that is signed in, or null when nobody is.
  String? get email;

  /// Sends a code to [email]. Throws an [AccountException] that says
  /// why when it could not.
  Future<void> sendCode(String email);

  /// Signs in with the [code] that was sent to [email]. Throws an
  /// [AccountException] for a wrong or expired code.
  Future<void> checkCode(String email, String code);

  Future<void> signOut();

  /// What proves to riffster.xyz and to the song store who is asking.
  /// Null when signed out, or when it could not be renewed.
  Future<String?> token();
}

/// Something about the login went wrong. [message] is written to be
/// shown as it is.
class AccountException implements Exception {
  const AccountException(this.message);

  final String message;

  @override
  String toString() => message;
}
