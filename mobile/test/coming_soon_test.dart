import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goods_ng_mobile/src/state/features_controller.dart';
import 'package:goods_ng_mobile/src/widgets/coming_soon.dart';
import 'package:provider/provider.dart';

/// Mirrors how the money screens gate themselves.
class _GatedScreen extends StatelessWidget {
  const _GatedScreen();

  @override
  Widget build(BuildContext context) {
    if (context.watch<FeaturesController>().comingSoon('payouts')) {
      return const ComingSoonScreen(title: 'Wallet & payouts', feature: 'payouts');
    }
    return const Scaffold(body: Text('Request payout'));
  }
}

Future<void> _pump(WidgetTester tester, FeaturesController features) async {
  await features.load();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(value: features, child: const MaterialApp(home: _GatedScreen())),
  );
}

void main() {
  test('reads the switched-off features', () async {
    final f = FeaturesController.withFetch(() async => {'coming_soon': ['checkout', 'flex']});
    expect(f.isLive('checkout'), isFalse); // not loaded yet: nothing is offered
    await f.load();
    expect(f.comingSoon('checkout'), isTrue);
    expect(f.isLive('flex'), isFalse);
    expect(f.isLive('payouts'), isTrue);
  });

  test('an older API without /features has everything live', () async {
    final f = FeaturesController.withFetch(() async => throw Exception('404'));
    await f.load();
    expect(f.isLive('checkout'), isTrue);
  });

  testWidgets('a switched-off screen shows the notice instead of its actions', (tester) async {
    await _pump(tester, FeaturesController.withFetch(() async => {'coming_soon': ['payouts']}));
    expect(find.text('Seller payouts are coming soon'), findsOneWidget);
    expect(find.text('Request payout'), findsNothing);
  });

  testWidgets('a live screen shows its actions', (tester) async {
    await _pump(tester, FeaturesController.withFetch(() async => {'coming_soon': <String>[]}));
    expect(find.text('Request payout'), findsOneWidget);
  });
}
