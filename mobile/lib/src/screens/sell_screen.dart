import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import '../theme.dart';
import 'auth/login_screen.dart';
import 'become_seller_screen.dart';
import 'seller/seller_dashboard.dart';

class SellScreen extends StatelessWidget {
  const SellScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (!auth.isLoggedIn) {
      return const LoginScreen(embedded: true);
    }
    if (!auth.isSeller) {
      return const _OpenStore();
    }
    return const SellerDashboard();
  }
}

class _OpenStore extends StatelessWidget {
  const _OpenStore();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
      children: [
        const Text(
          'Start selling',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Open a free store, list your products and reach buyers across Nigeria.',
          style: TextStyle(fontSize: 14, color: Brand.muted, height: 1.45),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: webCard(),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tintFor('store').bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.storefront_outlined,
                  size: 30,
                  color: tintFor('store').fg,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Turn your items into cash',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Chat, negotiate and get paid through Protected Checkout.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Brand.muted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              const _Benefit(
                icon: Icons.bolt_outlined,
                title: 'List in minutes',
                subtitle: 'Add photos, price and delivery options',
              ),
              const _Benefit(
                icon: Icons.forum_outlined,
                title: 'Chat & negotiate',
                subtitle: 'Respond to offers in one inbox',
              ),
              const _Benefit(
                icon: Icons.verified_user_outlined,
                title: 'Protected payouts',
                subtitle: 'Funds released after delivery confirmation',
              ),
              const _Benefit(
                icon: Icons.insights_outlined,
                title: 'Know your numbers',
                subtitle: 'Views, saves and enquiries per listing',
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BecomeSellerScreen(),
                    ),
                  ),
                  child: const Text('Open my store'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Brand.brand50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: Brand.brand700),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11.5, color: Brand.muted),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.check_circle_rounded,
            size: 16,
            color: Brand.brand400,
          ),
        ],
      ),
    );
  }
}
