import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase/supabase.dart';

import 'account.dart';

/// Riffster's own Supabase project. Both values are made to ship
/// inside an app: the key only lets someone ask, and the database
/// decides what each login may see. The secret key is not here and
/// never will be.
const riffsterSupabaseUrl = 'https://zhhxskavcfyaduabmwrv.supabase.co';
const riffsterSupabaseKey = 'sb_publishable_3SGO7UxQPFGmip57m2RZnA_PB2JTPFg';

/// The login, kept by Supabase.
///
/// The session is one small file beside the settings. Supabase's
/// Flutter package would keep it for us, but it brings six plugins
/// along. The plain Dart package brings none, and keeping a session is
/// reading and writing one file.
class SupabaseAccount extends ChangeNotifier implements Account {
  /// [sessionFile] is where the login is kept between launches. A test
  /// passes its own [client] so nothing leaves the machine.
  SupabaseAccount({required File sessionFile, SupabaseClient? client})
    : _file = sessionFile,
      client = client ?? _newClient() {
    _events = this.client.auth.onAuthStateChange.listen(
      _onAuthState,
      // A token that could not be renewed, because the network is
      // down. The session on file is still good for next time.
      onError: (Object _) {},
    );
  }

  /// Opens the login the way the app does: the file beside the
  /// settings, and whoever was signed in last time signed in again.
  static Future<SupabaseAccount> open() async {
    final folder = await getApplicationSupportDirectory();
    final account = SupabaseAccount(
      sessionFile: File('${folder.path}/account.json'),
    );
    await account.restore();
    return account;
  }

  static SupabaseClient _newClient() {
    return SupabaseClient(
      riffsterSupabaseUrl,
      riffsterSupabaseKey,
      // The other flow, PKCE, is for a sign-in that leaves the app and
      // comes back through a link. A typed code never leaves, and the
      // package refuses to send one under PKCE without extra storage.
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
  }

  final File _file;

  /// The connection to the project. The song store uses it too, so
  /// every request carries this login.
  final SupabaseClient client;
  late final StreamSubscription<AuthState> _events;

  @override
  String? get email => client.auth.currentUser?.email;

  /// The id the database knows this login by, or null when signed out.
  String? get userId => client.auth.currentUser?.id;

  /// Signs in whoever is on file. No file is a first launch, and a
  /// file that cannot be read is thrown away.
  ///
  /// This does not wait on the network. A session past its hour is
  /// still put back, and the client renews it by itself, straight away
  /// when it can and later when it cannot.
  Future<void> restore() async {
    final String kept;
    try {
      kept = _file.readAsStringSync();
    } on FileSystemException {
      return;
    }
    try {
      await client.auth.setInitialSession(kept);
    } catch (_) {
      // Catches everything on purpose. The package reads the file with
      // casts, and a damaged file fails those as an Error, which
      // `on Exception` would let through to stop the app opening.
      _forget();
    }
  }

  @override
  Future<void> sendCode(String email) {
    return _ask(() => client.auth.signInWithOtp(email: email.trim()));
  }

  @override
  Future<void> checkCode(String email, String code) {
    return _ask(
      () => client.auth.verifyOTP(
        type: OtpType.email,
        email: email.trim(),
        token: code.trim(),
      ),
    );
  }

  @override
  Future<void> signOut() async {
    try {
      await client.auth.signOut();
    } on AuthException {
      // The client forgets the login on this machine first and tells
      // the server second. With no network the second half fails, and
      // this machine is signed out all the same.
    }
  }

  @override
  Future<String?> token() async {
    try {
      // Renews the token first when its hour is up.
      return (await client.auth.getSession())?.accessToken;
    } on AuthException {
      return null;
    }
  }

  @override
  void dispose() {
    unawaited(_events.cancel());
    unawaited(client.dispose());
    super.dispose();
  }

  /// Runs one request and turns what can go wrong into words.
  Future<void> _ask(Future<Object?> Function() request) async {
    try {
      await request();
    } on AuthRetryableFetchException {
      throw const AccountException(
        'Could not reach the sign-in server. Check the connection.',
      );
    } on AuthException catch (error) {
      throw AccountException(switch (error.code) {
        'otp_expired' => 'That code is wrong or has run out. Send a new one.',
        'over_email_send_rate_limit' =>
          'Too many codes sent. Wait a minute and try again.',
        'validation_failed' => 'That does not look like an email address.',
        _ => error.message,
      });
    }
  }

  /// Every change to the login passes through here: signed in, the
  /// token renewed, signed out. The file follows it.
  void _onAuthState(AuthState state) {
    final session = state.session;
    if (session == null) {
      _forget();
    } else {
      _keep(jsonEncode(session.toJson()));
    }
    notifyListeners();
  }

  void _keep(String session) {
    try {
      _file.writeAsStringSync(session);
    } on FileSystemException {
      // The folder is locked or gone. The login lasts until the app
      // closes, and they sign in again next time.
    }
  }

  void _forget() {
    try {
      _file.deleteSync();
    } on FileSystemException {
      // Already gone.
    }
  }
}
