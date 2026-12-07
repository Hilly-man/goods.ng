import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/main.dart' as app;
import 'package:goods_ng_mobile/src/screens/auth/login_screen.dart';
import 'package:goods_ng_mobile/src/widgets/product_cards.dart';
import 'package:integration_test/integration_test.dart';

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  int seconds = 20,
}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('browse, sign in and search listings', (tester) async {
    await app.main();
    await _waitFor(tester, find.text('Buy. Sell. Trade with'));

    // The Account tab shows the login screen while signed out.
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
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), 'buyer@demo.goods.ng');
      await tester.enterText(fields.at(1), 'GoodsNG2026!');
      final button = find.descendant(
        of: find.byType(LoginScreen),
        matching: find.widgetWithText(FilledButton, 'Sign in'),
      );
      await tester.tap(button);
      await tester.pump();

      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (DateTime.now().isBefore(deadline) &&
          find.byType(LoginScreen).evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 250));
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      expect(find.byType(LoginScreen), findsNothing);
    }

    if (find.textContaining('buyer@demo.goods.ng').evaluate().isEmpty) {
      await tester.tap(find.text('Account').last);
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.textContaining('buyer@demo.goods.ng'), findsWidgets);

    // Open search from the sticky header, then run a query.
    await tester.tap(find.text('I am looking for…').last);
    await tester.pump(const Duration(seconds: 1));
    await _waitFor(tester, find.text('All ads'));

    await tester.enterText(find.byType(TextField).first, 'iphone');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _waitFor(tester, find.byType(ProductGridCard), seconds: 20);
    expect(find.byType(ProductGridCard), findsWidgets);
  });
}
