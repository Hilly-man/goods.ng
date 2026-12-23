import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'seller_common.dart';
import '../../state/features_controller.dart';
import '../../widgets/coming_soon.dart';

class SellerSubscriptionScreen extends StatefulWidget {
  const SellerSubscriptionScreen({super.key});

  @override
  State<SellerSubscriptionScreen> createState() =>
      _SellerSubscriptionScreenState();
}

class _SellerSubscriptionScreenState extends State<SellerSubscriptionScreen> {
  Map<String, dynamic>? _me;
  List<Map<String, dynamic>> _plans = const [];
  bool _loading = true;
  String? _error;
  bool _busy = false;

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
        api.getJson('/subscriptions/me'),
        api.get('/subscriptions/plans'),
      ]);
      if (!mounted) return;
      setState(() {
        _me = asMap(results[0]);
        _plans = asMapList(results[1]);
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

  Future<void> _subscribe(Map<String, dynamic> plan) async {
    setState(() => _busy = true);
    try {
      final data = await context.read<ApiClient>().post(
        '/subscriptions',
        body: {'plan_code': asString(plan['code'])},
      );
      final url = asString(asMap(data)['authorization_url']);
      if (!mounted) return;
      if (url != null && url.isNotEmpty) {
        final uri = Uri.tryParse(url);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        if (mounted) showSnack(context, 'Complete the payment in the browser');
      } else {
        showSnack(context, 'Subscription created');
      }
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _soon => context.watch<FeaturesController>().comingSoon('premium');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Subscription')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading subscription…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final active = asMap(_me?['active']);
    final plan = asMap(active['plan']);
    final history = asMapList(_me?['history']);

    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          if (_soon) ...[
            const ComingSoonCard(feature: 'premium'),
            const SizedBox(height: 12),
          ],
          if (active.isNotEmpty)
            Container(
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
                        Icons.workspace_premium_rounded,
                        color: Brand.accent400,
                        size: 22,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        asString(plan['name']) ?? 'Premium',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Brand.accent500,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'ACTIVE',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: Brand.brand800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Renews ${dateLabel(asDate(active['current_period_end']))}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${asInt(active['featured_remaining'])} of ${asString(plan['featured_listing_quota']) ?? asInt(plan['featured_listing_quota'])} featured credits left',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: webCard(),
              child: const Text(
                'You are on the free plan. Upgrade to Premium for a badge, storefront banner, contact buttons and featured listing credits.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Brand.muted,
                ),
              ),
            ),
          const SizedBox(height: 16),
          const Text(
            'Plans',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final p in _plans)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: webCard(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          asString(p['name']) ?? 'Plan',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        money(p['price']),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${asInt(p['interval_days'])} days · ${asInt(p['featured_listing_quota'])} featured credits',
                    style: const TextStyle(fontSize: 11.5, color: Brand.muted),
                  ),
                  const SizedBox(height: 8),
                  for (final feature
                      in (p['features'] is List
                          ? p['features'] as List
                          : const []))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: Brand.brand600,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              feature.toString(),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _busy || _soon ? null : () => _subscribe(p),
                    child: Text(
                      asString(p['code']) == asString(plan['code'])
                          ? 'Renew plan'
                          : 'Subscribe',
                    ),
                  ),
                ],
              ),
            ),
          if (history.isNotEmpty) ...[
            const SizedBox(height: 8),
            SellerSection(
              title: 'History',
              child: Column(
                children: [
                  for (final item in history)
                    SellerBalanceRow(
                      label:
                          '${asString(item['plan']) ?? 'Plan'} · ${dateLabel(asDate(item['created_at']))}',
                      value:
                          '${(asString(item['status']) ?? '').replaceAll('_', ' ')} · ${money(item['amount'])}',
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
