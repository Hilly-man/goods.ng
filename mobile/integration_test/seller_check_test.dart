import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/main.dart' as app;
import 'package:goods_ng_mobile/src/screens/auth/login_screen.dart';
import 'package:integration_test/integration_test.dart';

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  int seconds = 25,
}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

Future<void> _hold(
  WidgetTester tester,
  String marker, {
  int seconds = 8,
}) async {
  debugPrint(marker);
  for (var i = 0; i < seconds * 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('seller dashboard and wallet', (tester) async {
    await app.main();
    await _waitFor(tester, find.text('Buy. Sell. Trade with'));

    if (find.byType(LoginScreen).evaluate().isEmpty &&
        find.text('Sign in').evaluate().isNotEmpty) {
      await tester.tap(find.text('Sign in').last);
      await tester.pump(const Duration(seconds: 1));
    }
    if (find.byType(LoginScreen).evaluate().isNotEmpty) {
      final fields = find.descendant(
        of: find.byType(LoginScreen),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.at(0), 'chinedu@demo.goods.ng');
      await tester.enterText(fields.at(1), 'GoodsNG2026!');
      await tester.tap(
        find.descendant(
          of: find.byType(LoginScreen),
          matching: find.widgetWithText(FilledButton, 'Sign in'),
        ),
      );
      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (DateTime.now().isBefore(deadline) &&
          find.byType(LoginScreen).evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 250));
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }

    await tester.tap(find.text('Sell').last);
    await _waitFor(tester, find.text('Seller dashboard'));
    await _waitFor(tester, find.text('Wallet'));
    await _hold(tester, 'DASHBOARD_READY', seconds: 10);

    for (
      var i = 0;
      i < 10 && find.text('Wallet & payouts').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.tap(find.text('Wallet & payouts').first);
    await _waitFor(tester, find.text('Available to withdraw'));
    await _hold(tester, 'WALLET_READY', seconds: 10);

    expect(find.text('Available to withdraw'), findsWidgets);
  });
}
