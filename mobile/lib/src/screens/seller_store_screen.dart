import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../theme.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';
import '../widgets/product_cards.dart';

class SellerStoreScreen extends StatefulWidget {
  const SellerStoreScreen({super.key, required this.slug});

  final String slug;

  @override
  State<SellerStoreScreen> createState() => _SellerStoreScreenState();
}

class _SellerStoreScreenState extends State<SellerStoreScreen> {
  SellerCard? _seller;
  String? _description;
  String? _bannerUrl;
  String? _businessHours;
  String? _website;
  int _activeListings = 0;

  List<ProductCard> _products = const [];
  int _page = 1;
  int _pages = 1;
  bool _loadingProducts = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = context.read<ApiClient>();
    try {
      final results = await Future.wait<dynamic>([
        api.getJson('/sellers/${widget.slug}'),
        api.getJson(
          '/sellers/${widget.slug}/products',
          query: {'page': 1, 'page_size': 20},
        ),
      ]);
      if (!mounted) return;
      final store = results[0] as Map<String, dynamic>;
      final page = PageResult.fromJson(
        results[1] as Map<String, dynamic>,
        ProductCard.fromJson,
      );
      setState(() {
        _seller = SellerCard.fromJson(store);
        _description = asString(store['description']);
        _bannerUrl = asString(store['banner_url']);
        _businessHours = asString(store['business_hours']);
        _website = asString(store['website']);
        _activeListings = asInt(store['active_listings']);
        _products = page.items;
        _pages = page.pages;
        _page = 1;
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

  Future<void> _loadMore() async {
    if (_loadingProducts || _page >= _pages) return;
    setState(() => _loadingProducts = true);
    try {
      final data = await context.read<ApiClient>().getJson(
        '/sellers/${widget.slug}/products',
        query: {'page': _page + 1, 'page_size': 20},
      );
      final page = PageResult.fromJson(data, ProductCard.fromJson);
      if (mounted) {
        setState(() {
          _products = [..._products, ...page.items];
          _page += 1;
          _pages = page.pages;
          _loadingProducts = false;
        });
      }
    } on ApiException {
      if (mounted) setState(() => _loadingProducts = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const LoadingView(message: 'Loading store…'),
      );
    }
    if (_error != null || _seller == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorView(message: _error ?? 'Store not found', onRetry: _load),
      );
    }
    final seller = _seller!;
    return Scaffold(
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.pixels >
              notification.metrics.maxScrollExtent - 400) {
            _loadMore();
          }
          return false;
        },
        child: RefreshIndicator(
          color: Brand.brand600,
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 150,
                backgroundColor: Brand.brand800,
                foregroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_bannerUrl != null && _bannerUrl!.isNotEmpty)
                        AppImage(url: _bannerUrl)
                      else
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Brand.brand800, Brand.brand600],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Brand.brand800.withValues(alpha: 0.85),
                            ],
                            stops: const [0.4, 1],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -34),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Brand.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SellerAvatar(
                                name: seller.storeName,
                                logoUrl: seller.logoUrl,
                                size: 60,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            seller.storeName,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w900,
                                              height: 1.2,
                                            ),
                                          ),
                                        ),
                                        if (seller.isPremium) ...[
                                          const SizedBox(width: 6),
                                          const PremiumBadge(compact: true),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    VerifiedBadge(
                                      level: seller.verificationLevel,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          size: 14,
                                          color: Brand.premium,
                                        ),
                                        const SizedBox(width: 2),
                                        Text(
                                          '${seller.ratingAvg} · ${seller.ratingCount} reviews',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Brand.muted,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    MetaText(
                                      '${seller.city ?? ''}${seller.city != null ? ', ' : ''}${seller.state ?? ''}',
                                      icon: Icons.location_on_outlined,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: Brand.line),
                                bottom: BorderSide(color: Brand.line),
                              ),
                            ),
                            child: Row(
                              children: [
                                _StoreStat(
                                  value: '$_activeListings',
                                  label: 'Listings',
                                ),
                                _StoreStat(
                                  value: '${seller.completedSales}',
                                  label: 'Sales',
                                ),
                                _StoreStat(
                                  value: seller.ratingAvg,
                                  label: 'Rating',
                                ),
                              ],
                            ),
                          ),
                          if ((_description ?? '').isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              _description!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.5,
                                color: Brand.ink,
                              ),
                            ),
                          ],
                          if ((_businessHours ?? '').isNotEmpty) ...[
                            const SizedBox(height: 10),
                            MetaText(
                              _businessHours!,
                              icon: Icons.schedule_rounded,
                            ),
                          ],
                          if ((_website ?? '').isNotEmpty) ...[
                            const SizedBox(height: 6),
                            MetaText(_website!, icon: Icons.language_rounded),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Transform.translate(
                    offset: const Offset(0, -22),
                    child: Text(
                      'Listings ($_activeListings)',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: _products.isEmpty
                    ? const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 30),
                          child: Center(
                            child: Text(
                              'No active listings yet.',
                              style: TextStyle(color: Brand.muted),
                            ),
                          ),
                        ),
                      )
                    : SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.56,
                            ),
                        delegate: SliverChildBuilderDelegate((context, i) {
                          final product = _products[i];
                          return ProductGridCard(
                            product: product,
                            onTap: () => openProduct(context, product.slug),
                          );
                        }, childCount: _products.length),
                      ),
              ),
              if (_loadingProducts)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 24),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Brand.brand500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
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
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: Brand.muted),
          ),
        ],
      ),
    );
  }
}
