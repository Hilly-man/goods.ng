import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/main.dart' as app;
import 'package:goods_ng_mobile/src/screens/search_screen.dart';
import 'package:integration_test/integration_test.dart';

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  int seconds = 30,
}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 250));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

Future<void> _hold(
  WidgetTester tester,
  String marker, {
  int seconds = 4,
}) async {
  debugPrint(marker);
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Location picker in the search bar filters by place', (
    tester,
  ) async {
    await app.main();
    await _waitFor(tester, find.text('Buy. Sell. Trade with'));
    await _hold(tester, 'LOCATION_HOME', seconds: 3);

    // Home: All Nigeria -> pick a city -> opens search there.
    await tester.tap(find.bySemanticsLabel('Location: All Nigeria'));
    await _waitFor(tester, find.text('Search by city or region'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Search by city or region'),
      'Lekki',
    );
    await _waitFor(tester, find.text('Lekki, Lagos'));
    await _hold(tester, 'LOCATION_SHEET', seconds: 3);
    await tester.ensureVisible(find.text('Lekki, Lagos'));
    await tester.tap(find.text('Lekki, Lagos'));
    await _waitFor(tester, find.byType(SearchScreen));
    await _waitFor(tester, find.bySemanticsLabel('Location: Lekki, Lagos'));
    await _hold(tester, 'LOCATION_LEKKI', seconds: 5);

    // Search screen: switch to a whole region.
    await tester.tap(find.bySemanticsLabel('Location: Lekki, Lagos'));
    await _waitFor(tester, find.text('Search by city or region'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Search by city or region'),
      'Rivers',
    );
    await _waitFor(tester, find.text('Rivers'));
    await tester.ensureVisible(find.text('Rivers').last);
    await tester.tap(find.text('Rivers').last);
    await _waitFor(tester, find.bySemanticsLabel('Location: Rivers'));
    await _hold(tester, 'LOCATION_RIVERS', seconds: 5);
  });
}
