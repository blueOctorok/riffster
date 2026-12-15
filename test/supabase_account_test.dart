import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:riffster/account/account.dart';
import 'package:riffster/account/song_sync.dart';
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
/// every path that was requested, in order. [songs] answers a request
/// to the songs table, for the test that has one.
SupabaseClient _server(
  List<String> asked, {
  Object? Function(Request request)? songs,
}) {
  return SupabaseClient(
    'https://stand-in.test',
    'not-a-real-key',
    authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    httpClient: MockClient((request) async {
      Response json(int status, Object body) {
        return Response(
          jsonEncode(body),
          status,
          headers: {'content-type': 'application/json'},
          // The database half of the package reads the request back
          // off the reply.
          request: request,
        );
      }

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
        '/rest/v1/songs' when songs != null => json(200, songs(request) ?? []),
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

  test('songs go to and from the table as whoever is signed in', () async {
    final requests = <Request>[];
    final account = SupabaseAccount(
      sessionFile: file,
      client: _server(
        [],
        songs: (request) {
          requests.add(request);
          final query = request.url.queryParameters;
          if (request.method != 'GET') return null;
          return query['select'] == 'song_id'
              ? [
                  {'song_id': 'four-bass'},
                  {'song_id': 'six-guitar'},
                ]
              : [
                  {
                    'body': {'title': 'Four'},
                  },
                ];
        },
      ),
    );
    addTearDown(account.dispose);
    final songs = SupabaseSongs(account.client);

    // Signed out there is no user to file a song under.
    await expectLater(
      songs.put('four-bass', {'title': 'Four'}),
      throwsA(isA<AccountException>()),
    );
    expect(requests, isEmpty);

    await account.checkCode(_email, _rightCode);
    await songs.put('four-bass', {'title': 'Four'});
    expect(await songs.ids(), ['four-bass', 'six-guitar']);
    expect(await songs.bodies(['four-bass']), [
      {'title': 'Four'},
    ]);
    await songs.remove('four-bass');

    final [put, ids, bodies, remove] = requests;
    // Every one carries the login, which is what row security reads.
    for (final request in requests) {
      expect(request.headers['Authorization'], 'Bearer $_accessToken');
    }
    expect(put.method, 'POST');
    // "Replace the row with the same key", and not "fail if it is there".
    expect(put.headers['Prefer'], contains('resolution=merge-duplicates'));
    expect(jsonDecode(put.body), {
      'user_id': 'user-1',
      'song_id': 'four-bass',
      'body': {'title': 'Four'},
      'updated_at': isA<String>(),
    });
    expect(ids.url.queryParameters, {'select': 'song_id'});
    expect(bodies.url.queryParameters['song_id'], contains('four-bass'));
    expect(remove.method, 'DELETE');
    expect(remove.url.queryParameters, {'song_id': 'eq.four-bass'});
  });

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
