import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:riffster/account/account.dart';
import 'package:riffster/account/supabase_account.dart';
import 'package:supabase/supabase.dart';

// The real login code, with a stand-in for the server. Nothing here
// reaches the network: every request lands in a function in this file.

const _email = 'player@example.com';
const _rightCode = '123456';

/// A token shaped like the real thing: three parts, and a middle part
/// that says when it runs out. This one is good until the year 2100,
/// so the client has no reason to ask for a new one.
final _accessToken = [
  base64Url.encode(utf8.encode('{"alg":"none"}')),
  base64Url.encode(utf8.encode('{"exp":4102444800,"sub":"user-1"}')),
  'made-up',
].join('.').replaceAll('=', '');

final _session = {
  'access_token': _accessToken,
  'token_type': 'bearer',
  'expires_in': 3600,
  'refresh_token': 'refresh-1',
  'user': {
    'id': 'user-1',
    'aud': 'authenticated',
    'email': _email,
    'app_metadata': <String, Object?>{},
    'user_metadata': <String, Object?>{},
    'created_at': '2026-12-14T00:00:00Z',
  },
};

/// The sign-in server, as far as these tests need one. [asked] is
/// every path that was requested, in order.
SupabaseClient _server(List<String> asked) {
  Response json(int status, Object body) {
    return Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
  }

  return SupabaseClient(
    'https://stand-in.test',
    'not-a-real-key',
    authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    httpClient: MockClient((request) async {
      asked.add(request.url.path);
      final body = request.body.isEmpty
          ? const <String, Object?>{}
          : jsonDecode(request.body) as Map<String, Object?>;
      return switch (request.url.path) {
        '/auth/v1/otp' => json(200, const <String, Object?>{}),
        '/auth/v1/verify' when body['token'] == _rightCode => json(
          200,
          _session,
        ),
        '/auth/v1/verify' => json(403, {
          'code': 403,
          'error_code': 'otp_expired',
          'msg': 'Token has expired or is invalid',
        }),
        '/auth/v1/logout' => Response('', 204),
        _ => json(404, {'msg': 'No such page'}),
      };
    }),
  );
}

void main() {
  late Directory folder;
  late File file;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('riffster-account');
    file = File('${folder.path}/account.json');
  });

  tearDown(() => folder.deleteSync(recursive: true));

  /// One launch of the app: the login as it opens, with whatever is
  /// on file read back.
  Future<(SupabaseAccount, List<String>)> launch() async {
    final asked = <String>[];
    final account = SupabaseAccount(sessionFile: file, client: _server(asked));
    addTearDown(account.dispose);
    await account.restore();
    return (account, asked);
  }

  test('a code signs in, and the next launch is still signed in', () async {
    final (first, asked) = await launch();
    expect(first.email, isNull);
    expect(await first.token(), isNull);

    await first.sendCode(' $_email ');
    await first.checkCode(_email, _rightCode);
    expect(asked, ['/auth/v1/otp', '/auth/v1/verify']);
    expect(first.email, _email);
    // The file is written when the client says someone signed in.
    await pumpEventQueue();
    expect(file.existsSync(), isTrue);

    // The app closes and opens again. Nothing is asked of the server:
    // the login comes back from the file alone.
    final (second, askedAgain) = await launch();
    expect(second.email, _email);
    expect(second.userId, 'user-1');
    expect(await second.token(), _accessToken);
    expect(askedAgain, isEmpty);
  });

  test('signing out forgets the login for the next launch too', () async {
    final (first, _) = await launch();
    await first.checkCode(_email, _rightCode);
    await pumpEventQueue();

    var told = 0;
    first.addListener(() => told++);
    await first.signOut();
    await pumpEventQueue();
    expect(first.email, isNull);
    expect(told, 1);
    expect(file.existsSync(), isFalse);

    final (second, _) = await launch();
    expect(second.email, isNull);
  });

  test(
    'a wrong code is refused in plain words, and nobody is signed in',
    () async {
      final (account, _) = await launch();

      await expectLater(
        account.checkCode(_email, '000000'),
        throwsA(
          isA<AccountException>().having(
            (error) => error.message,
            'message',
            'That code is wrong or has run out. Send a new one.',
          ),
        ),
      );
      expect(account.email, isNull);
      expect(file.existsSync(), isFalse);
    },
  );

  test('a damaged login file is a first launch, not a crash', () async {
    for (final damaged in ['not json', '{"access_token": 7}', '[]']) {
      file.writeAsStringSync(damaged);
      final (account, asked) = await launch();
      expect(account.email, isNull, reason: damaged);
      expect(file.existsSync(), isFalse, reason: damaged);
      expect(asked, isEmpty, reason: damaged);
    }
  });
}
