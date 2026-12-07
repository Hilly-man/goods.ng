import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../navigation.dart';
import '../../state/auth_controller.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../create_listing_screen.dart';
import '../my_listings_screen.dart';
import '../orders_screen.dart';
import 'seller_ads_screen.dart';
import 'seller_analytics_screen.dart';
import 'seller_common.dart';
import 'seller_earnings_screen.dart';
import 'seller_offers_screen.dart';
import 'seller_promotions_screen.dart';
import 'seller_reviews_screen.dart';
import 'seller_subscription_screen.dart';
import 'seller_verification_screen.dart';
import 'seller_wallet_screen.dart';
import 'store_settings_screen.dart';

class SellerDashboard extends StatefulWidget {
  const SellerDashboard({super.key});

  @override
  State<SellerDashboard> createState() => _SellerDashboardState();
}

class _SellerDashboardState extends State<SellerDashboard> {
  Map<String, dynamic>? _stats;
  Map<String, dynamic>? _seller;
  Map<String, dynamic>? _wallet;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<ApiClient>();
      final results = await Future.wait<dynamic>([
        api.getJson('/sellers/me/dashboard'),
        api.getJson('/sellers/me'),
        api.getJson('/seller/wallet'),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = asMap(results[0]);
        _seller = asMap(results[1]);
        _wallet = asMap(results[2]);
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  void _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final seller = _seller;
    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          const Text(
            'Seller dashboard',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const SizedBox(
              height: 360,
              child: LoadingView(message: 'Loading your business…'),
            )
          else if (_error != null)
            SizedBox(
              height: 320,
              child: ErrorView(message: _error!, onRetry: _load),
            )
          else ...[
            _StoreCard(
              seller: seller ?? const {},
              sellerSummary: user?.seller,
              onViewStore: () => openSeller(
                context,
                user?.seller?.slug ?? asString(seller?['slug']) ?? '',
              ),
              onSettings: () => _push(const StoreSettingsScreen()),
            ),
            const SizedBox(height: 12),
            _WalletCard(
              wallet: _wallet ?? const {},
              onOpen: () => _push(const SellerWalletScreen()),
            ),
            const SizedBox(height: 14),
            _StatsGrid(stats: _stats ?? const {}),
            const SizedBox(height: 16),
            const Text(
              'Quick actions',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.add_box_outlined,
                    label: 'New listing',
                    accent: true,
                    onTap: () => _push(const CreateListingScreen()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.inventory_2_outlined,
                    label: 'My listings',
                    onTap: () => _push(const MyListingsScreen()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.receipt_long_outlined,
                    label: 'Orders',
                    onTap: () => _push(const OrdersScreen(seller: true)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.handshake_outlined,
                    label: 'Offers',
                    onTap: () => _push(const SellerOffersScreen()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Business tools',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            SellerActionTile(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Wallet & payouts',
              subtitle: 'Available balance, withdrawals and payout history',
              trailingText: money(_wallet?['available']),
              onTap: () => _push(const SellerWalletScreen()),
            ),
            SellerActionTile(
              icon: Icons.payments_outlined,
              title: 'Earnings',
              subtitle: 'Released funds and order transactions',
              onTap: () => _push(const SellerEarningsScreen()),
            ),
            SellerActionTile(
              icon: Icons.insights_outlined,
              title: 'Analytics',
              subtitle: 'Views, contacts and top listings',
              onTap: () => _push(const SellerAnalyticsScreen()),
            ),
            SellerActionTile(
              icon: Icons.verified_user_outlined,
              title: 'Verification',
              subtitle: verificationLabel(
                asString(seller?['verification_level']),
              ),
              onTap: () => _push(const SellerVerificationScreen()),
            ),
            SellerActionTile(
              icon: Icons.storefront_outlined,
              title: 'Store settings',
              subtitle: 'Logo, banner, contact details and hours',
              onTap: () => _push(const StoreSettingsScreen()),
            ),
            SellerActionTile(
              icon: Icons.local_offer_outlined,
              title: 'Promotions',
              subtitle: 'Boost listings and use featured credits',
              onTap: () => _push(const SellerPromotionsScreen()),
            ),
            SellerActionTile(
              icon: Icons.workspace_premium_outlined,
              title: 'Subscription',
              subtitle: asBool(seller?['is_premium'])
                  ? 'Premium plan active'
                  : 'Upgrade to Premium',
              onTap: () => _push(const SellerSubscriptionScreen()),
            ),
            SellerActionTile(
              icon: Icons.campaign_outlined,
              title: 'Ads & boosts',
              subtitle: 'Impressions, clicks and bump allowances',
              onTap: () => _push(const SellerAdsScreen()),
            ),
            SellerActionTile(
              icon: Icons.star_outline_rounded,
              title: 'Reviews',
              subtitle: 'Ratings and public replies',
              onTap: () => _push(const SellerReviewsScreen()),
            ),
            SellerActionTile(
              icon: Icons.receipt_long_outlined,
              title: 'Seller orders',
              subtitle: 'Accept, dispatch and track protected orders',
              onTap: () => openOrders(context, seller: true),
            ),
          ],
        ],
      ),
    );
  }
}

class _StoreCard extends StatelessWidget {
  const _StoreCard({
    required this.seller,
    required this.sellerSummary,
    required this.onViewStore,
    required this.onSettings,
  });

  final Map<String, dynamic> seller;
  final SellerSummary? sellerSummary;
  final VoidCallback onViewStore;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final tint = tintFor(asString(seller['slug']) ?? 'store');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: webCard(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: tint.bg,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  (asString(seller['store_name']) ?? 'S')
                      .substring(0, 1)
                      .toUpperCase(),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: tint.fg,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      asString(seller['store_name']) ??
                          sellerSummary?.storeName ??
                          'Your store',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        VerifiedBadge(
                          level: asString(seller['verification_level']),
                        ),
                        if (asBool(seller['is_premium'])) const PremiumBadge(),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onSettings,
                icon: const Icon(
                  Icons.settings_outlined,
                  size: 20,
                  color: Brand.brand700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _StoreStat(
                  value: asString(seller['rating_avg']) ?? '0',
                  label: 'Rating',
                ),
              ),
              Expanded(
                child: _StoreStat(
                  value: '${asInt(seller['completed_sales'])}',
                  label: 'Sales',
                ),
              ),
              Expanded(
                child: _StoreStat(
                  value: '${asInt(seller['rating_count'])}',
                  label: 'Reviews',
                ),
              ),
              TextButton(
                onPressed: onViewStore,
                child: const Text('View store'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StoreStat extends StatelessWidget {
  const _StoreStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        Text(label, style: const TextStyle(fontSize: 10.5, color: Brand.muted)),
      ],
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({required this.wallet, required this.onOpen});

  final Map<String, dynamic> wallet;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Brand.brand800, Brand.brand700],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 18,
                  color: Brand.accent400,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Wallet',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                const Text(
                  'Manage',
                  style: TextStyle(
                    color: Brand.accent400,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: Brand.accent400,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              money(wallet['available']),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
            const Text(
              'Available to withdraw',
              style: TextStyle(color: Colors.white60, fontSize: 11),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _WalletSmall(
                  label: 'In escrow',
                  value: money(wallet['in_escrow']),
                ),
                const SizedBox(width: 8),
                _WalletSmall(
                  label: 'Pending payouts',
                  value: money(wallet['pending_payouts']),
                ),
                const SizedBox(width: 8),
                _WalletSmall(
                  label: 'Withdrawn',
                  value: money(wallet['withdrawn']),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletSmall extends StatelessWidget {
  const _WalletSmall({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 9.5, color: Colors.white60),
            ),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});

  final Map<String, dynamic> stats;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        'Active listings',
        '${asInt(stats['active_listings'])}',
        Icons.inventory_2_outlined,
      ),
      ('Views', '${asInt(stats['product_views'])}', Icons.visibility_outlined),
      (
        'Enquiries',
        '${asInt(stats['enquiries'])}',
        Icons.mode_comment_outlined,
      ),
      (
        'Pending orders',
        '${asInt(stats['pending_orders'])}',
        Icons.schedule_outlined,
      ),
      (
        'Completed orders',
        '${asInt(stats['completed_orders'])}',
        Icons.check_circle_outline_rounded,
      ),
      (
        'Revenue',
        money(stats['revenue_completed'], compactAbove: true),
        Icons.payments_outlined,
      ),
    ];
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (var j = i; j < i + 2 && j < items.length; j++) ...[
                  if (j > i) const SizedBox(width: 8),
                  Expanded(
                    child: SellerStatTile(
                      label: items[j].$1,
                      value: items[j].$2,
                      icon: items[j].$3,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: accent ? Brand.accent500 : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent ? Brand.accent500 : Brand.line),
        ),
        child: Column(
          children: [
            Icon(icon, size: 21, color: Brand.brand800),
            const SizedBox(height: 5),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
