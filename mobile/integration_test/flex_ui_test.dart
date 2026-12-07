import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/main.dart' as app;
import 'package:goods_ng_mobile/src/core/api_client.dart';
import 'package:goods_ng_mobile/src/models/models.dart';
import 'package:goods_ng_mobile/src/screens/auth/login_screen.dart';
import 'package:goods_ng_mobile/src/screens/flex/flex_application_screen.dart';
import 'package:goods_ng_mobile/src/screens/flex/flex_checkout_screen.dart';
import 'package:goods_ng_mobile/src/screens/flex/flex_hub_screen.dart';
import 'package:provider/provider.dart';
import 'package:integration_test/integration_test.dart';

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  int seconds = 30,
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
  int seconds = 7,
}) async {
  debugPrint(marker);
  for (var i = 0; i < seconds * 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('goods flex screens render', (tester) async {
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
      await tester.enterText(fields.at(0), 'buyer@demo.goods.ng');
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

    final ctx = tester.element(find.byType(Navigator).first);
    final api = ctx.read<ApiClient>();
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );

    navigator.push(MaterialPageRoute(builder: (_) => const FlexHubScreen()));
    await _waitFor(tester, find.text('Available to spend'));
    await _hold(tester, 'HUB_READY');
    navigator.pop();
    await tester.pump(const Duration(seconds: 1));

    final data = await api.getJson(
      '/products/panasonic-20l-solo-microwave-oven-white-2d3f6319',
    );
    final product = ProductDetail.fromJson(data);
    navigator.push(
      MaterialPageRoute(builder: (_) => FlexCheckoutScreen(product: product)),
    );
    await _waitFor(tester, find.text('Repayment plan'));
    await _hold(tester, 'CHECKOUT_READY');
    navigator.pop();
    await tester.pump(const Duration(seconds: 1));

    final application = asMap(
      await api.post(
        '/bnpl/applications',
        body: {
          'product_id': product.id,
          'quantity': 1,
          'delivery_option_index': 0,
          'address': {
            'full_name': 'Adaeze Nwosu',
            'phone': '08031112222',
            'state': 'Lagos',
            'city': 'Yaba',
            'street': '12 Herbert Macaulay Way',
          },
          'tenor_months': 3,
          'consent': true,
        },
      ),
    );
    final id = asString(application['id']);
    if (id != null && application['status'] != 'declined') {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => FlexApplicationScreen(applicationId: id),
        ),
      );
      await _waitFor(tester, find.textContaining('Accept & pay'));
      await _hold(tester, 'TERMS_READY');
      navigator.pop();
      await tester.pump(const Duration(seconds: 1));
      await api.post('/bnpl/applications/$id/withdraw');
    }
  });
}
