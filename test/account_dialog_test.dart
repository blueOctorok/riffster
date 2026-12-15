import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_account.dart';
import 'support/open_app.dart';

const _email = 'player@example.com';

String _chip(WidgetTester tester) {
  final label = find.byKey(const Key('account-chip-label'));
  return tester.widget<Text>(label).data!;
}

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('account-chip')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an email and a six-digit code sign in, and the rail says who', (
    tester,
  ) async {
    final account = FakeAccount();
    await openApp(tester, account: account);
    expect(_chip(tester), 'Sign in');

    await _openDialog(tester);
    FilledButton button(String key) =>
        tester.widget<FilledButton>(find.byKey(Key(key)));
    // Nothing to send until there is an address.
    expect(button('account-send').onPressed, isNull);

    await tester.enterText(find.byKey(const Key('account-email')), _email);
    await tester.pump();
    await tester.tap(find.byKey(const Key('account-send')));
    await tester.pumpAndSettle();
    expect(account.sentTo, [_email]);
    expect(find.text('We sent six digits to $_email.'), findsOneWidget);

    // Five digits is not a code yet.
    await tester.enterText(find.byKey(const Key('account-code')), '12345');
    await tester.pump();
    expect(button('account-check').onPressed, isNull);

    await tester.enterText(find.byKey(const Key('account-code')), '654321');
    await tester.pump();
    await tester.tap(find.byKey(const Key('account-check')));
    await tester.pumpAndSettle();
    expect(
      find.text('That code is wrong or has run out. Send a new one.'),
      findsOneWidget,
    );
    expect(account.email, isNull);

    await tester.enterText(
      find.byKey(const Key('account-code')),
      FakeAccount.code,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('account-check')));
    await tester.pumpAndSettle();

    expect(account.email, _email);
    expect(find.byKey(const Key('account-signed-in')), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(_chip(tester), _email);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a launch that is already signed in says so, and can sign out', (
    tester,
  ) async {
    final account = FakeAccount(email: _email);
    await openApp(tester, account: account);
    expect(_chip(tester), _email);

    await _openDialog(tester);
    await tester.tap(find.byKey(const Key('account-sign-out')));
    await tester.pumpAndSettle();

    expect(account.email, isNull);
    // The dialog turns back to the first page.
    expect(find.byKey(const Key('account-email')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_chip(tester), 'Sign in');
  });

  testWidgets('a code that could not be sent says why, and stays on the '
      'email page', (tester) async {
    final account = FakeAccount()
      ..failWith = 'Could not reach the sign-in server. Check the connection.';
    await openApp(tester, account: account);
    await _openDialog(tester);

    await tester.enterText(find.byKey(const Key('account-email')), _email);
    await tester.pump();
    await tester.tap(find.byKey(const Key('account-send')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('account-problem')), findsOneWidget);
    expect(find.byKey(const Key('account-email')), findsOneWidget);
    expect(find.byKey(const Key('account-code')), findsNothing);
  });

  testWidgets('the rail still fits with the account chip on it', (
    tester,
  ) async {
    // A long address is cut short and does not push the rail wider.
    await openApp(
      tester,
      account: FakeAccount(email: 'a.very.long.name.indeed@example.com'),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(const Key('account-chip'))).width, 172);
  });
}
