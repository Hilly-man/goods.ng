import 'package:flutter/material.dart';

import '../theme.dart';

const _copy = <String, (String, String)>{
  'checkout': (
    'Protected Checkout is coming soon',
    "Soon you'll pay through Goods.ng and your money will be held until you confirm delivery. "
        'Until then, chat with the seller in the app, inspect the item in person before you pay, '
        'meet in a public place and never pay in advance.',
  ),
  'flex': (
    'Goods Flex is coming soon',
    'Paying in instalments opens once our licensed lending partner is live.',
  ),
  'payouts': (
    'Seller payouts are coming soon',
    'Withdrawals to your bank account open together with Protected Checkout. '
        'Nothing is held in your wallet until then.',
  ),
  'premium': (
    'Premium plans are coming soon',
    "You'll be able to upgrade once online payments are live. Everything else on your store works today.",
  ),
  'promotions': (
    'Paid promotions are coming soon',
    'TOP and Boost packages open once online payments are live.',
  ),
};

/// Amber notice for a feature that is switched off for now.
class ComingSoonCard extends StatelessWidget {
  const ComingSoonCard({super.key, required this.feature, this.compact = false});

  final String feature;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (title, body) = _copy[feature] ?? ('Coming soon', '');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.amber50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Brand.amber200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule, size: 18, color: Brand.amber900),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.amber900),
                ),
              ),
            ],
          ),
          if (!compact && body.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(body, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Brand.amber900)),
          ],
        ],
      ),
    );
  }
}

/// A whole screen replaced by the notice while its feature is coming soon.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, required this.feature});

  final String title;
  final String feature;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ComingSoonCard(feature: feature),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Go back'),
          ),
        ],
      ),
    );
  }
}
