import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../account/account.dart';
import '../music/create_riff.dart';

/// Where Create sends its requests.
final riffsterGenerateUrl = Uri.parse('https://riffster.xyz/api/generate');

/// Create's line to the AI, as the rest of the app sees it. It tells
/// its listeners when [left] changes.
abstract interface class CreateService implements Listenable {
  /// Generations left this month. Null when that is not known: nobody
  /// is signed in, or the site has not been asked yet.
  int? get left;

  /// Asks the site how many are left. A failure leaves [left] as it
  /// was, because the number is only there to be read.
  Future<void> refreshLeft();

  /// Sends one request and comes back with the reply. It throws a
  /// [CreateFailure] when there is none.
  Future<String> send(CreateRequest request);
}

/// The real one. The AI key is on riffster.xyz and never in the app.
/// What goes out is the words and the player's login token, and the
/// site counts the generation against that login.
class RiffsterCreate extends ChangeNotifier implements CreateService {
  /// A test passes its own [client], so nothing leaves the machine.
  RiffsterCreate({required this.account, http.Client? client})
    : _client = client ?? http.Client() {
    account.addListener(_onAccount);
  }

  final Account account;
  final http.Client _client;

  /// The key the site sent with the last reply. Sent back with a
  /// second try, it tells the site not to count that try again.
  String? _retryKey;

  int? _left;

  @override
  int? get left => _left;

  @override
  Future<void> refreshLeft() async {
    final token = await account.token();
    if (token == null) return _setLeft(null);
    try {
      final response = await _client
          .get(riffsterGenerateUrl, headers: _headers(token))
          .timeout(const Duration(seconds: 20));
      if (_decoded(response.body) case {'left': final int left}) {
        _setLeft(left);
      }
    } on Exception {
      // No network. The count stays as it was.
    }
  }

  @override
  Future<String> send(CreateRequest request) async {
    final token = await account.token();
    if (token == null) throw const CreateFailure('Sign in to use Create.');
    final http.Response response;
    try {
      response = await _client
          .post(
            riffsterGenerateUrl,
            headers: _headers(token),
            body: jsonEncode({
              'prompt': request.prompt,
              if (request.wholeSong) 'wholeSong': true,
              if (request.secondTry && _retryKey != null) 'retry': _retryKey,
            }),
          )
          // A whole song can take minutes to write. Past this the site
          // has given up too.
          .timeout(const Duration(minutes: 6));
    } on Exception {
      throw const CreateFailure(
        'Could not reach riffster.xyz. Check the connection.',
      );
    }
    final body = _decoded(response.body);
    if (body case {'left': final int left}) _setLeft(left);
    if (response.statusCode == 200) {
      if (body case {'text': final String text}) {
        final retry = body['retry'];
        _retryKey = retry is String ? retry : null;
        return text;
      }
    }
    // The site says why in words meant for the player.
    throw CreateFailure(switch (body) {
      {'message': final String message} => message,
      _ => 'The site did not answer. Try again in a minute.',
    });
  }

  @override
  void dispose() {
    account.removeListener(_onAccount);
    _client.close();
    super.dispose();
  }

  /// A different login has a different count.
  void _onAccount() {
    if (account.email == null) _setLeft(null);
  }

  void _setLeft(int? left) {
    if (left == _left) return;
    _left = left;
    notifyListeners();
  }
}

Map<String, String> _headers(String token) {
  return {'authorization': 'Bearer $token', 'content-type': 'application/json'};
}

/// The reply as a JSON object, or null when it is anything else, such
/// as an error page from a server in between.
Map<String, Object?>? _decoded(String body) {
  try {
    final json = jsonDecode(body);
    return json is Map<String, Object?> ? json : null;
  } on FormatException {
    return null;
  }
}
