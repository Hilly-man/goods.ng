import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../models/models.dart';
import '../../navigation.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../my_listings_screen.dart';
import 'seller_common.dart';

class SellerAdsScreen extends StatefulWidget {
  const SellerAdsScreen({super.key});

  @override
  State<SellerAdsScreen> createState() => _SellerAdsScreenState();
}

class _SellerAdsScreenState extends State<SellerAdsScreen> {
  Map<String, dynamic>? _data;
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
      final data = await context.read<ApiClient>().getJson(
        '/seller/ads/summary',
      );
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ads & boosts')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading ad performance…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final d = _data ?? const {};
    final placements = asMap(d['by_placement']);
    final bumps = asMap(d['bumps']);
    final top = asMapList(d['top_listings']);
    final fromAds = asMap(d['from_ads']);

    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: SellerStatTile(
                  label: 'Impressions',
                  value: '${asInt(d['impressions'])}',
                  icon: Icons.visibility_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SellerStatTile(
                  label: 'Clicks',
                  value: '${asInt(d['clicks'])}',
                  icon: Icons.ads_click_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SellerStatTile(
                  label: 'CTR',
                  value: '${d['ctr'] ?? 0}%',
                  icon: Icons.percent_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SellerSection(
            title: 'Performance by placement',
            child: Column(
              children: [
                for (final entry in placements.entries)
                  SellerBalanceRow(
                    label:
                        '${entry.key.toString().replaceAll('_', ' ')} · ${asInt(asMap(entry.value)['clicks'])} clicks',
                    value: '${asInt(asMap(entry.value)['impressions'])} views',
                  ),
              ],
            ),
          ),
          SellerSection(
            title: 'Daily bumps',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SellerBalanceRow(
                  label: 'Allowed this period',
                  value: '${asInt(bumps['allowed'])}',
                ),
                SellerBalanceRow(
                  label: 'Used',
                  value: '${asInt(bumps['used'])}',
                ),
                SellerBalanceRow(
                  label: 'Remaining',
                  value: '${asInt(bumps['remaining'])}',
                  strong: true,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Bump a listing to move it back to the top of search results.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Brand.muted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MyListingsScreen()),
                  ),
                  child: const Text('Bump a listing from My listings'),
                ),
              ],
            ),
          ),
          SellerSection(
            title:
                'From ads (${asInt(fromAds['attribution_days'])}-day attribution)',
            child: Column(
              children: [
                SellerBalanceRow(
                  label: 'Visits',
                  value: '${asInt(fromAds['visits'])}',
                ),
                SellerBalanceRow(
                  label: 'Orders',
                  value: '${asInt(fromAds['orders'])}',
                ),
              ],
            ),
          ),
          SellerSection(
            title: 'Top promoted listings',
            child: top.isEmpty
                ? const Text(
                    'No promoted listings yet.',
                    style: TextStyle(fontSize: 13, color: Brand.muted),
                  )
                : Column(
                    children: [
                      for (final item in top)
                        InkWell(
                          onTap: () => openProduct(
                            context,
                            asString(item['slug']) ?? '',
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    asString(item['title']) ?? 'Listing',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${asInt(item['impressions'])} views · ${asInt(item['clicks'])} clicks',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Brand.muted,
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: Brand.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
