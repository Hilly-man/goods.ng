import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';
import '../widgets/product_cards.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeFeed? _feed;
  List<Category> _categories = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _error = null);
    try {
      final api = context.read<ApiClient>();
      final responses = await Future.wait<dynamic>([
        api.get('/products/feed/home'),
        api.get('/categories'),
      ]);
      if (!mounted) return;
      final categories = asMapList(responses[1]).map(Category.fromJson).toList()
        ..sort((a, b) => b.listingCount.compareTo(a.listingCount));
      setState(() {
        _feed = HomeFeed.fromJson(asMap(responses[0]));
        _categories = categories;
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

  void _openSearch({
    String? category,
    bool premium = false,
    bool verified = false,
    String sort = 'relevance',
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchScreen(
          initialCategory: category,
          initialPremium: premium,
          initialVerified: verified,
          initialSort: sort,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewController = context.watch<ListingViewController>();
    final loggedIn = context.watch<AuthController>().isLoggedIn;
    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const _Hero(),
          if (_loading)
            const SizedBox(
              height: 360,
              child: LoadingView(message: 'Loading marketplace…'),
            )
          else if (_error != null)
            SizedBox(
              height: 360,
              child: ErrorView(
                message: _error!,
                onRetry: () {
                  setState(() => _loading = true);
                  _load();
                },
              ),
            )
          else if (_feed != null) ...[
            if (_categories.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: _CategoryTiles(
                  categories: _categories,
                  onOpen: (c) => _openSearch(category: c.slug),
                ),
              ),
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: _TrustStrip(),
            ),
            if (_feed!.featured.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 10),
                child: SectionHeader(
                  title: 'Featured listings',
                  subtitle: 'Promoted by sellers',
                  actionLabel: 'See all',
                  onAction: () => _openSearch(),
                ),
              ),
              _FeaturedRail(
                items: _feed!.featured.take(10).toList(),
                onOpen: (p) => openProduct(context, p.slug),
              ),
            ],
            if (_feed!.trending.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
                child: SectionHeader(
                  title: 'Trending now',
                  subtitle: 'Most viewed and saved this month',
                  actionLabel: 'See all',
                  onAction: () => _openSearch(),
                  trailing: _ViewToggle(controller: viewController),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ProductMasonry(
                  items: _feed!.trending.take(10).toList(),
                  view: viewController.isList,
                  onOpen: (p) => openProduct(context, p.slug),
                ),
              ),
            ],
            if (_feed!.recent.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 22, 12, 8),
                child: SectionHeader(
                  title: 'Recently listed',
                  subtitle: 'Fresh ads from across Nigeria',
                  actionLabel: 'See all',
                  onAction: () => _openSearch(sort: 'newest'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ProductMasonry(
                  items: _feed!.recent.take(15).toList(),
                  view: viewController.isList,
                  onOpen: (p) => openProduct(context, p.slug),
                ),
              ),
            ],
            if (_feed!.verifiedSellers.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 22, 12, 8),
                child: SectionHeader(
                  title: 'Verified sellers',
                  subtitle: 'Identity or business verified by Goods.ng',
                  actionLabel: 'See all',
                  onAction: () => _openSearch(verified: true),
                ),
              ),
              _SellerRail(
                sellers: _feed!.verifiedSellers,
                onOpen: (s) => openSeller(context, s.slug),
              ),
            ],
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 22, 12, 0),
              child: _HowItWorks(),
            ),
            if (!loggedIn)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: webCard(),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        color: Brand.brand700,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Have something to sell? Post a free ad on Goods.ng.',
                          style: TextStyle(fontSize: 13, height: 1.35),
                        ),
                      ),
                      TextButton(
                        onPressed: () => openLogin(context),
                        child: const Text('Sign in'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 24),
            const _SiteFooter(),
          ],
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Brand.brand800, Brand.brand700],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Buy. Sell. Trade with',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const Text(
            'Confidence.',
            style: TextStyle(
              color: Brand.accent500,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryTiles extends StatelessWidget {
  const _CategoryTiles({required this.categories, required this.onOpen});

  final List<Category> categories;
  final ValueChanged<Category> onOpen;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 172,
      child: GridView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: categories.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 10,
          mainAxisExtent: 86,
        ),
        itemBuilder: (context, i) {
          final category = categories[i];
          return InkWell(
            onTap: () => onOpen(category),
            borderRadius: BorderRadius.circular(12),
            child: Column(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Brand.categoryTint,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: (category.imageUrl ?? '').isNotEmpty
                      ? AppImage(
                          url: category.imageUrl,
                          radius: 11,
                          fit: BoxFit.cover,
                        )
                      : Icon(
                          categoryIcon(category.icon, category.slug),
                          color: Brand.brand700,
                          size: 24,
                        ),
                ),
                const SizedBox(height: 4),
                Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

IconData categoryIcon(String? icon, String slug) {
  final name = (icon ?? '').isNotEmpty
      ? icon!
      : switch (slug) {
          'phones-tablets' => 'smartphone',
          'computers-accessories' => 'laptop',
          'electronics' => 'tv',
          'fashion' => 'shirt',
          'shoes-bags' => 'footprints',
          'home-furniture' => 'sofa',
          'home-appliances' => 'refrigerator',
          'vehicles' => 'car',
          'automobile-parts' => 'wrench',
          'property-real-estate' => 'building-2',
          'beauty-personal-care' => 'sparkles',
          'sports-fitness' => 'dumbbell',
          'baby-kids' => 'baby',
          'business-equipment' => 'briefcase',
          'industrial-equipment' => 'factory',
          'agriculture' => 'sprout',
          _ => 'package',
        };
  return switch (name) {
    'smartphone' => Icons.smartphone_rounded,
    'laptop' => Icons.laptop_mac_rounded,
    'tv' => Icons.tv_rounded,
    'shirt' => Icons.checkroom_rounded,
    'footprints' => Icons.directions_walk_rounded,
    'sofa' => Icons.weekend_rounded,
    'refrigerator' => Icons.kitchen_rounded,
    'car' => Icons.directions_car_rounded,
    'wrench' => Icons.build_rounded,
    'building-2' => Icons.apartment_rounded,
    'sparkles' => Icons.auto_awesome_rounded,
    'dumbbell' => Icons.fitness_center_rounded,
    'baby' => Icons.child_friendly_rounded,
    'briefcase' => Icons.work_outline_rounded,
    'factory' => Icons.factory_rounded,
    'sprout' => Icons.eco_rounded,
    _ => Icons.inventory_2_outlined,
  };
}

class _TrustStrip extends StatefulWidget {
  const _TrustStrip();

  @override
  State<_TrustStrip> createState() => _TrustStripState();
}

class _TrustStripState extends State<_TrustStrip> {
  late final PageController _controller = PageController(
    viewportFraction: 0.88,
  );
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_controller.hasClients) return;
      final next = (_page + 1) % 2;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 250,
      child: PageView(
        controller: _controller,
        onPageChanged: (i) => setState(() => _page = i),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: _TrustCard(
              gradient: const [Brand.brand700, Brand.brand900],
              watermark: Icons.verified_user_rounded,
              eyebrow: 'BUYER PROTECTION',
              eyebrowColor: Brand.accent400,
              title: 'Your money is safeguarded until you confirm delivery',
              body:
                  'Pay with Goods.ng Protected Checkout. If the item doesn\u2019t arrive or isn\u2019t as described, we step in.',
              link: 'Learn how it works',
              onTap: () => _showInfo(
                context,
                'Buyer Protection',
                'Protected Checkout holds your payment with our licensed escrow partner until you confirm delivery. '
                    'If the item does not arrive or is not as described, open a dispute and our team will step in.',
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: _TrustCard(
              gradient: const [Brand.accent400, Brand.accent500],
              watermark: Icons.account_balance_wallet_rounded,
              eyebrow: 'GOODS FLEX',
              eyebrowColor: Brand.brand800,
              textColor: Brand.ink,
              bodyColor: Brand.ink.withValues(alpha: 0.75),
              title: 'Buy now, pay in 3 or 6 monthly instalments',
              body:
                  'Pay 40% today, then spread the 60% balance over 3 or 6 months at 3% per month, subject to approval.',
              link: 'Check eligibility',
              onTap: () => _showInfo(
                context,
                'Goods Flex',
                'Buy now and pay in 3 or 6 monthly instalments. Pay 40% today, then spread the balance at 3% per month. '
                    'Financing is provided by our licensed lending partner and is subject to approval.',
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showInfo(BuildContext context, String title, String body) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.paddingOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: Brand.muted,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrustCard extends StatelessWidget {
  const _TrustCard({
    required this.gradient,
    required this.watermark,
    required this.eyebrow,
    required this.eyebrowColor,
    required this.title,
    required this.body,
    required this.link,
    required this.onTap,
    this.textColor = Colors.white,
    this.bodyColor = const Color(0xCCFFFFFF),
  });

  final List<Color> gradient;
  final IconData watermark;
  final String eyebrow;
  final Color eyebrowColor;
  final String title;
  final String body;
  final String link;
  final VoidCallback onTap;
  final Color textColor;
  final Color bodyColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradient,
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -30,
                top: -30,
                child: Icon(
                  watermark,
                  size: 120,
                  color: Colors.white.withValues(
                    alpha: textColor == Colors.white ? 0.08 : 0.1,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: eyebrowColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: bodyColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        link,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 15,
                        color: textColor,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedRail extends StatefulWidget {
  const _FeaturedRail({required this.items, required this.onOpen});

  final List<ProductCard> items;
  final ValueChanged<ProductCard> onOpen;

  @override
  State<_FeaturedRail> createState() => _FeaturedRailState();
}

class _FeaturedRailState extends State<_FeaturedRail> {
  final _controller = ScrollController();
  Timer? _timer;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 3500), (_) {
      if (!_controller.hasClients || _paused) return;
      final width = (MediaQuery.sizeOf(context).width - 24 - 16) / 3 + 8;
      final max = _controller.position.maxScrollExtent;
      final next = _controller.offset + width;
      if (next >= max - 4) {
        _controller.animateTo(
          0,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOut,
        );
      } else {
        _controller.animateTo(
          next,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardWidth = (MediaQuery.sizeOf(context).width - 24 - 16) / 3;
    return Listener(
      onPointerDown: (_) => _paused = true,
      onPointerUp: (_) {
        Future<void>.delayed(const Duration(seconds: 6), () => _paused = false);
      },
      child: SizedBox(
        height: cardWidth * 0.75 + 100,
        child: ListView.separated(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: widget.items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final item = widget.items[i];
            return SizedBox(
              width: cardWidth,
              child: ProductGridCard(
                product: item,
                compact: true,
                masonry: false,
                onTap: () => widget.onOpen(item),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SellerRail extends StatelessWidget {
  const _SellerRail({required this.sellers, required this.onOpen});

  final List<SellerCard> sellers;
  final ValueChanged<SellerCard> onOpen;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width * 0.72;
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: sellers.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) => SizedBox(
          width: width,
          child: SellerRailCard(
            seller: sellers[i],
            onTap: () => onOpen(sellers[i]),
          ),
        ),
      ),
    );
  }
}

class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.controller});

  final ListingViewController controller;

  @override
  Widget build(BuildContext context) {
    final nextIsList = !controller.isList;
    return GestureDetector(
      onTap: controller.toggle,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Brand.line),
        ),
        alignment: Alignment.center,
        child: Icon(
          nextIsList ? Icons.view_list_rounded : Icons.grid_view_rounded,
          size: 20,
          color: Brand.ink,
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const steps = [
      (
        Icons.forum_outlined,
        'Find & chat',
        'Search thousands of listings, chat with sellers in-app and ask questions.',
      ),
      (
        Icons.handshake_outlined,
        'Negotiate',
        'Make an offer. Sellers can accept, decline or counter — the agreed price carries into checkout.',
      ),
      (
        Icons.verified_user_outlined,
        'Pay protected',
        'Pay through Protected Checkout. Funds are held by our licensed escrow partner.',
      ),
      (
        Icons.inventory_2_outlined,
        'Confirm & done',
        'Inspect your item and confirm. Only then is the seller paid. Problems? Open a dispute.',
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: webCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'How Goods.ng works',
            actionLabel: 'Learn more',
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Brand.brand50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(steps[i].$1, size: 20, color: Brand.brand700),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${i + 1}. ${steps[i].$2}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        steps[i].$3,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Brand.muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Brand.amber50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Brand.amber200),
            ),
            child: const Text(
              'Prefer to deal directly? Premium sellers can be reached by WhatsApp or phone. '
              'Deals completed outside Goods.ng Protected Checkout are not covered by escrow protection or our dispute process.',
              style: TextStyle(
                fontSize: 12,
                color: Brand.amber900,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SiteFooter extends StatelessWidget {
  const _SiteFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      color: Brand.brand800,
      child: Column(
        children: [
          const BrandWordmark(onDark: true, size: 18),
          const SizedBox(height: 8),
          Text(
            'Buy. Sell. Trade with Confidence.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '© ${DateTime.now().year} Goods.ng · support@goods.ng',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
