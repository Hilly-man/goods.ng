import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/main.dart' as app;
import 'package:goods_ng_mobile/src/screens/product_detail_screen.dart';
import 'package:goods_ng_mobile/src/widgets/product_cards.dart';
import 'package:integration_test/integration_test.dart';

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  int seconds = 20,
}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 250));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('open a listing and scroll through details', (tester) async {
    await app.main();
    await _waitFor(tester, find.text('Buy. Sell. Trade with'));

    // Scroll past the category grid and trust cards to the listing sections.
    for (
      var i = 0;
      i < 4 && find.byType(ProductGridCard).evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 500));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    await _waitFor(tester, find.byType(ProductGridCard));

    await tester.ensureVisible(find.byType(ProductGridCard).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(ProductGridCard).first);
    await _waitFor(tester, find.byType(ProductDetailScreen), seconds: 25);
    await tester.pump(const Duration(seconds: 2));

    debugPrint('DETAIL_TOP_READY');
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }

    await tester.drag(find.byType(ListView).last, const Offset(0, -700));
    await tester.pump(const Duration(seconds: 1));
    debugPrint('DETAIL_MID_READY');
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }

    await tester.drag(find.byType(ListView).last, const Offset(0, -1200));
    await tester.pump(const Duration(seconds: 1));
    debugPrint('DETAIL_BOTTOM_READY');
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }

    expect(find.byType(ProductDetailScreen), findsOneWidget);
  });
}
