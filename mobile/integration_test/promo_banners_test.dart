import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/main.dart' as app;
import 'package:goods_ng_mobile/src/screens/search_screen.dart';
import 'package:goods_ng_mobile/src/widgets/promo_banners.dart';
import 'package:integration_test/integration_test.dart';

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

/// Expects an admin-made banner "Up to 30% off phones this week" linking to /search?q=phone.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Home shows admin promo banners and opens their link', (tester) async {
    await app.main();
    await _waitFor(tester, find.text('Buy. Sell. Trade with'));
    await _waitFor(tester, find.byType(PromoBannerStrip));
    await tester.ensureVisible(find.byType(PromoBannerStrip));
    await tester.pump();
    await _waitFor(tester, find.text('Up to 30% off phones this week'));
    debugPrint('BANNER_VISIBLE');
    await tester.tap(find.text('Up to 30% off phones this week'));
    await _waitFor(tester, find.byType(SearchScreen));
    await _hold(tester, 'BANNER_OPENED', seconds: 5);
  });
}
