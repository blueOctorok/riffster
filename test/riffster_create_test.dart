import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:riffster/create/riffster_create.dart';
import 'package:riffster/music/create_riff.dart';

import 'support/fake_account.dart';

// The app's half of the generate route. The site here is a function
// in this file, so nothing reaches the network, and there is no key to
// reach it with: the app does not have one.

const _email = 'player@example.com';

Response _json(int status, Object body) {
  return Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

Matcher _failsWith(String message) {
  return throwsA(
    isA<CreateFailure>().having((error) => error.message, 'message', message),
  );
}

void main() {
  late FakeAccount account;
  late List<Request> requests;

  /// The app's line to a site that answers with [answer].
  RiffsterCreate createWith(Response Function(Request request) answer) {
    final create = RiffsterCreate(
      account: account,
      client: MockClient((request) async {
        requests.add(request);
        return answer(request);
      }),
    );
    addTearDown(create.dispose);
    return create;
  }

  setUp(() {
    account = FakeAccount(email: _email);
    requests = [];
  });

  test('a request goes to the site with the login, and the reply comes '
      'back', () async {
    final create = createWith(
      (_) => _json(200, {'text': 'FEEL rock', 'left': 9, 'retry': 'key-1'}),
    );
    var told = 0;
    create.addListener(() => told++);

    expect(await create.send(const CreateRequest('write a riff')), 'FEEL rock');

    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.url, Uri.parse('https://riffster.xyz/api/generate'));
    expect(request.headers['authorization'], 'Bearer token-for-$_email');
    expect(jsonDecode(request.body), {'prompt': 'write a riff'});
    expect(create.left, 9);
    expect(told, 1);
  });

  test(
    'a second try carries the key the first reply came with, once',
    () async {
      var replies = 0;
      final create = createWith((_) {
        replies++;
        return _json(200, {
          'text': 'reply $replies',
          'left': 9,
          // The site sends no key with a second try: it has been used.
          'retry': replies == 1 ? 'key-1' : null,
        });
      });

      await create.send(const CreateRequest('first'));
      await create.send(const CreateRequest('again', secondTry: true));
      await create.send(const CreateRequest('and again', secondTry: true));

      expect(
        [for (final request in requests) jsonDecode(request.body)],
        [
          {'prompt': 'first'},
          {'prompt': 'again', 'retry': 'key-1'},
          {'prompt': 'and again'},
        ],
      );
    },
  );

  test('a whole song says so, on the first try and the second', () async {
    final create = createWith(
      (_) => _json(200, {'text': 'reply', 'left': 9, 'retry': 'key-1'}),
    );

    await create.send(const CreateRequest('a song', wholeSong: true));
    await create.send(
      const CreateRequest('again', wholeSong: true, secondTry: true),
    );

    expect(
      [for (final request in requests) jsonDecode(request.body)],
      [
        {'prompt': 'a song', 'wholeSong': true},
        {'prompt': 'again', 'wholeSong': true, 'retry': 'key-1'},
      ],
    );
  });

  test('a fresh request never carries an old key', () async {
    final create = createWith(
      (_) => _json(200, {'text': 'reply', 'left': 9, 'retry': 'key-1'}),
    );

    await create.send(const CreateRequest('first'));
    await create.send(const CreateRequest('something new'));

    expect(jsonDecode(requests.last.body), {'prompt': 'something new'});
  });

  test('what the site says is what the player is told', () async {
    final create = createWith(
      (_) => _json(429, {
        'message': 'No generations left this month. They come back on the 1st.',
        'left': 0,
      }),
    );

    await expectLater(
      create.send(const CreateRequest('one more')),
      _failsWith('No generations left this month. They come back on the 1st.'),
    );
    expect(create.left, 0);
  });

  test('a reply that is not the site talking is a plain failure', () async {
    for (final broken in [
      Response('<html>Bad gateway</html>', 502),
      Response('', 200),
      _json(200, {'left': 3}),
      _json(200, {'text': 7}),
      _json(200, ['text']),
    ]) {
      final create = createWith((_) => broken);
      await expectLater(
        create.send(const CreateRequest('write a riff')),
        _failsWith('The site did not answer. Try again in a minute.'),
        reason: broken.body,
      );
    }
  });

  test('no network is said in plain words', () async {
    final create = createWith(
      (_) => throw const SocketException('No route to host'),
    );

    await expectLater(
      create.send(const CreateRequest('write a riff')),
      _failsWith('Could not reach riffster.xyz. Check the connection.'),
    );
  });

  test('signed out, nothing is sent at all', () async {
    await account.signOut();
    final create = createWith((_) => _json(200, {'text': 'reply'}));

    await expectLater(
      create.send(const CreateRequest('write a riff')),
      _failsWith('Sign in to use Create.'),
    );
    await create.refreshLeft();
    expect(requests, isEmpty);
    expect(create.left, isNull);
  });

  test('the count is asked for, and forgotten when they sign out', () async {
    final create = createWith((_) => _json(200, {'left': 7}));

    await create.refreshLeft();
    expect(requests.single.method, 'GET');
    expect(
      requests.single.headers['authorization'],
      'Bearer token-for-$_email',
    );
    expect(create.left, 7);

    await account.signOut();
    expect(create.left, isNull);
  });

  test('a count that cannot be fetched leaves the last one showing', () async {
    var online = true;
    final create = createWith((_) {
      if (!online) throw const SocketException('No route to host');
      return _json(200, {'left': 7});
    });
    await create.refreshLeft();

    online = false;
    await create.refreshLeft();
    expect(create.left, 7);
  });
}
