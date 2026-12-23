import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../state/features_controller.dart';
import '../../widgets/coming_soon.dart';

class SellerPromotionsScreen extends StatefulWidget {
  const SellerPromotionsScreen({super.key});

  @override
  State<SellerPromotionsScreen> createState() => _SellerPromotionsScreenState();
}

class _SellerPromotionsScreenState extends State<SellerPromotionsScreen> {
  List<Map<String, dynamic>> _packages = const [];
  List<ProductCard> _products = const [];
  int _featuredRemaining = 0;
  bool _premium = false;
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
        api.get('/promotions/packages'),
        api.getJson(
          '/seller/products',
          query: {'status': 'active', 'page_size': 100},
        ),
        api.getJson('/subscriptions/me'),
      ]);
      if (!mounted) return;
      final active = asMap(asMap(results[2])['active']);
      setState(() {
        _packages = asMapList(results[0]);
        _products = asMapList(
          asMap(results[1])['items'],
        ).map(ProductCard.fromJson).toList();
        _premium = active.isNotEmpty;
        _featuredRemaining = asInt(active['featured_remaining']);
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

  Future<ProductCard?> _chooseProduct() async {
    if (_products.isEmpty) {
      showSnack(context, 'You need an active listing first', error: true);
      return null;
    }
    return showDialog<ProductCard>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose a listing'),
        content: SizedBox(
          width: double.maxFinite,
          height: 340,
          child: ListView.builder(
            itemCount: _products.length,
            itemBuilder: (context, i) {
              final product = _products[i];
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  product.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${money(product.price)} · ${product.city}, ${product.state}',
                ),
                onTap: () => Navigator.pop(context, product),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  Future<void> _featureWithPlan() async {
    final product = await _chooseProduct();
    if (product == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<ApiClient>().post(
        '/subscriptions/feature-listing',
        body: {'product_id': product.id, 'days': 7},
      );
      if (mounted) showSnack(context, 'Listing featured with your plan credit');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buyPackage(Map<String, dynamic> package) async {
    final product = await _chooseProduct();
    if (product == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final data = await context.read<ApiClient>().post(
        '/promotions',
        body: {
          'product_id': product.id,
          'package_code': asString(package['code']),
        },
      );
      final map = asMap(data);
      final url = asString(map['authorization_url']);
      if (!mounted) return;
      if (url != null && url.isNotEmpty) {
        final uri = Uri.tryParse(url);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        if (mounted) {
          showSnack(context, 'Complete the promotion payment in the browser');
        }
      } else {
        showSnack(context, 'Promotion created');
      }
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _soon => context.watch<FeaturesController>().comingSoon('promotions');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Promotions')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading promotions…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          if (_soon) ...[
            const ComingSoonCard(feature: 'promotions'),
            const SizedBox(height: 12),
          ],
          if (_premium)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: webCard(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Brand.premium,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Featured listing credits',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '$_featuredRemaining left',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Your Premium plan includes featured listing credits each period. Use one to feature a live listing for 7 days.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Brand.muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _busy || _featuredRemaining <= 0
                        ? null
                        : _featureWithPlan,
                    child: Text(
                      _featuredRemaining > 0
                          ? 'Feature a listing'
                          : 'No credits left this period',
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: webCard(),
              child: const Text(
                'Featured listing credits are included with a Premium subscription. You can still buy a one-off promotion package below.',
                style: TextStyle(fontSize: 12, color: Brand.muted, height: 1.4),
              ),
            ),
          const SizedBox(height: 14),
          const Text(
            'Promotion packages',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final package in _packages)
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
                          '${asString(package['name']) ?? 'Promotion'} · ${asInt(package['days'])} days',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        money(package['price']),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    asString(package['tagline']) ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Brand.muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _busy || _soon ? null : () => _buyPackage(package),
                    child: const Text('Promote a listing'),
                  ),
                ],
              ),
            ),
          const Text(
            'Payments are processed by our payment partner. Promotions start immediately after successful payment.',
            style: TextStyle(fontSize: 11, color: Brand.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}
