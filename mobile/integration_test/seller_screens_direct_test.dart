import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/main.dart' as app;
import 'package:goods_ng_mobile/src/screens/auth/login_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/bank_accounts_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_ads_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_analytics_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_earnings_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_offers_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_promotions_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_reviews_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_subscription_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_verification_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/seller_wallet_screen.dart';
import 'package:goods_ng_mobile/src/screens/seller/store_settings_screen.dart';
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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every seller screen renders', (tester) async {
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

    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );

    Future<void> check(Widget screen, Finder expect) async {
      navigator.push(MaterialPageRoute(builder: (_) => screen));
      await tester.pump(const Duration(milliseconds: 300));
      await _waitFor(tester, expect);
      await _settle(tester);
      navigator.pop();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await check(const SellerWalletScreen(), find.text('Balance breakdown'));
    await check(const SellerEarningsScreen(), find.text('Transactions'));
    await check(
      const SellerAnalyticsScreen(),
      find.text('Listing views per day'),
    );
    await check(
      const SellerVerificationScreen(),
      find.text('Current verification'),
    );
    await check(const StoreSettingsScreen(), find.text('Store details'));
    await check(
      const SellerPromotionsScreen(),
      find.text('Promotion packages'),
    );
    await check(const SellerSubscriptionScreen(), find.text('Plans'));
    await check(const SellerAdsScreen(), find.text('Impressions'));
    await check(const SellerReviewsScreen(), find.textContaining('reviews'));
    await check(const SellerOffersScreen(), find.text('Offers'));
    await check(const BankAccountsScreen(), find.text('Bank accounts'));
  });
}
