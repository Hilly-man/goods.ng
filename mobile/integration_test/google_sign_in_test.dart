import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/main.dart' as app;
import 'package:goods_ng_mobile/src/state/auth_controller.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

Future<void> _waitFor(WidgetTester tester, Finder finder, {int seconds = 30}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 250));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

Future<void> _hold(WidgetTester tester, String marker, {int seconds = 4}) async {
  debugPrint(marker);
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

/// Runs against a development API (no Google keys), where the button opens the labelled TEST screen.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Continue with Google signs a new user in', (tester) async {
    await app.main();
    await _waitFor(tester, find.text('Buy. Sell. Trade with'));
    final auth = tester.element(find.byType(MaterialApp)).read<AuthController>();
    if (auth.isLoggedIn) await auth.logout();
    await _waitFor(tester, find.text('Sign in'));

    await tester.tap(find.text('Sign in').last);
    await _waitFor(tester, find.text('Continue with Google'));
    await _hold(tester, 'GOOGLE_BUTTON_VISIBLE');

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await _waitFor(tester, find.textContaining('TEST ONLY'));

    final email = 'sim.${DateTime.now().millisecondsSinceEpoch}@example.com';
    await tester.enterText(find.widgetWithText(TextField, 'Google account email'), email);
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Simi Google');
    await _hold(tester, 'GOOGLE_DIALOG_FILLED', seconds: 3);
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));

    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (!auth.isLoggedIn && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    expect(auth.isLoggedIn, isTrue);
    expect(auth.user?.email, email);
    await _hold(tester, 'GOOGLE_SIGNED_IN', seconds: 5);
  });
}
