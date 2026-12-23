import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';
import '../widgets/product_cards.dart';
import '../widgets/web_header.dart';
import 'auth/login_screen.dart';
import 'chat_screen.dart';
import 'checkout_screen.dart';
import 'flex/flex_checkout_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.slug});

  final String slug;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  ProductDetail? _product;
  List<ProductCard> _similar = const [];
  bool _loading = true;
  String? _error;
  bool _favourite = false;
  bool _favBusy = false;
  bool _showSpecs = true;
  int _imageIndex = 0;

  // Offers lead straight to Protected Checkout, so they are hidden while it is coming soon.
  bool _offersLive = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadFeatures();
  }

  Future<void> _loadFeatures() async {
    var live = true; // an older API without /features has everything live
    try {
      final data = await context.read<ApiClient>().getJson('/features');
      final off = data['coming_soon'];
      live = !(off is List && off.contains('checkout'));
    } catch (_) {}
    if (mounted) setState(() => _offersLive = live);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = context.read<ApiClient>();
    try {
      final data = await api.getJson('/products/${widget.slug}');
      final product = ProductDetail.fromJson(data);
      if (!mounted) return;
      setState(() {
        _product = product;
        _favourite = product.isFavourite;
        _loading = false;
        _imageIndex = 0;
      });
      api.post('/products/${widget.slug}/view').catchError((_) => null);
      try {
        final similar = await api.get('/products/${widget.slug}/similar');
        if (mounted) {
          setState(
            () => _similar = asMapList(
              similar,
            ).map(ProductCard.fromJson).toList(),
          );
        }
      } catch (_) {
        // Similar listings are optional.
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

  bool get _isOwner {
    final user = context.read<AuthController>().user;
    return user?.seller != null &&
        _product != null &&
        user!.seller!.id == _product!.seller.id;
  }

  Future<void> _toggleFavourite() async {
    if (_requireLogin()) return;
    setState(() => _favBusy = true);
    try {
      final api = context.read<ApiClient>();
      final p = _product!;
      if (_favourite) {
        await api.delete('/products/${p.id}/favourite');
      } else {
        await api.post('/products/${p.id}/favourite');
      }
      if (mounted) setState(() => _favourite = !_favourite);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _favBusy = false);
    }
  }

  bool _requireLogin() {
    if (context.read<AuthController>().isLoggedIn) return false;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
    return true;
  }

  Future<void> _messageSeller() async {
    if (_requireLogin()) return;
    final controller = TextEditingController(
      text: 'Hello, is "${_product!.title}" still available?',
    );
    final body = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Message ${_product!.seller.storeName}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Your message',
                counterText: '',
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in [
                  'Is the price negotiable?',
                  'Where can I inspect it?',
                  'Do you deliver to my area?',
                ])
                  ActionChip(
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    onPressed: () => controller.text = t,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Keep chats on Goods.ng. Never pay in advance outside Protected Checkout.',
              style: TextStyle(fontSize: 11.5, color: Brand.muted, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Send message'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (body == null || body.isEmpty || !mounted) return;

    try {
      final data = await context.read<ApiClient>().post(
        '/conversations',
        body: {'product_id': _product!.id, 'body': body},
      );
      final conversationId = asString(asMap(data)['conversation_id']);
      if (conversationId != null && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatScreen(conversationId: conversationId),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _makeOffer() async {
    if (_requireLogin()) return;
    final product = _product!;
    final controller = TextEditingController(
      text: ((num.tryParse(product.price) ?? 0) * 0.9).toStringAsFixed(0),
    );
    final note = TextEditingController();
    final amount = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Make an offer',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Listed at ${money(product.price)}. The seller can accept, decline or counter.',
              style: const TextStyle(
                fontSize: 13,
                color: Brand.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Your offer (₦)',
                prefixText: '₦ ',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final r in [0.95, 0.9, 0.85])
                  ActionChip(
                    label: Text(
                      money(
                        ((num.tryParse(product.price) ?? 0) * r)
                            .floor()
                            .toString(),
                      ),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: () => controller.text =
                        ((num.tryParse(product.price) ?? 0) * r)
                            .floor()
                            .toString(),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: note,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Send offer'),
          ),
        ],
      ),
    );
    final noteText = note.text.trim();
    controller.dispose();
    note.dispose();
    if (amount == null || amount.isEmpty || !mounted) return;

    try {
      final data = await context.read<ApiClient>().post(
        '/negotiations',
        body: {
          'product_id': product.id,
          'amount': amount,
          if (noteText.isNotEmpty) 'note': noteText,
        },
      );
      final map = asMap(data);
      final conversationId = asString(map['conversation_id']);
      if (!mounted) return;
      showSnack(context, 'Offer sent to the seller');
      if (conversationId != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatScreen(conversationId: conversationId),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _buyNow() {
    if (_requireLogin()) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CheckoutScreen(product: _product!)),
    );
  }

  void _share() {
    final url =
        'https://goods-ng.vercel.app/item/${_product?.slug ?? widget.slug}';
    Clipboard.setData(ClipboardData(text: url));
    showSnack(context, 'Link copied to clipboard');
  }

  void _openFlex() {
    if (_requireLogin()) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FlexCheckoutScreen(product: _product!)),
    );
  }

  Future<void> _report() async {
    if (_requireLogin()) return;
    final reason = await showPrompt(
      context,
      title: 'Report listing',
      hint: 'Why are you reporting this listing?',
      confirmLabel: 'Submit',
    );
    if (reason == null || reason.isEmpty || !mounted) return;
    try {
      await context.read<ApiClient>().post(
        '/users/reports',
        body: {
          'target_type': 'product',
          'target_id': _product!.id,
          'reason': reason,
        },
      );
      if (mounted) {
        showSnack(context, 'Thanks — our team will review this listing');
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _openContactSheet() {
    if (_requireLogin()) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.paddingOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Contact seller',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _messageSeller();
              },
              icon: const Icon(Icons.mode_comment_outlined, size: 18),
              label: const Text('Chat with seller'),
            ),
            const SizedBox(height: 8),
            if (_product!.negotiable && _offersLive)
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _makeOffer();
                },
                icon: const Icon(Icons.handshake_outlined, size: 18),
                label: const Text('Make an offer'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Listing')),
        body: const LoadingView(message: 'Loading listing…'),
      );
    }
    if (_error != null || _product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Listing')),
        body: ErrorView(message: _error ?? 'Listing not found', onRetry: _load),
      );
    }

    final p = _product!;
    final images = p.images.isNotEmpty
        ? p.images
        : (p.thumbUrl != null
              ? [
                  ProductImage(
                    id: 'thumb',
                    url: p.thumbUrl!,
                    thumbUrl: p.thumbUrl!,
                  ),
                ]
              : <ProductImage>[]);
    final available = p.status == 'active' && p.quantity > 0;

    return Scaffold(
      body: Column(
        children: [
          WebHeader(showSearch: false, showBack: true, onSearchTap: () {}),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 28),
              children: [
                _Breadcrumb(category: p.category.name),
                const SizedBox(height: 8),
                _Gallery(
                  product: p,
                  images: images,
                  index: _imageIndex,
                  favourite: _favourite,
                  busy: _favBusy,
                  onFavourite: _toggleFavourite,
                  onIndex: (i) => setState(() => _imageIndex = i),
                ),
                const SizedBox(height: 12),
                _Article(
                  product: p,
                  showSpecs: _showSpecs,
                  onToggleSpecs: () => setState(() => _showSpecs = !_showSpecs),
                  onMessage: _messageSeller,
                  onOffer: _offersLive ? _makeOffer : null,
                  onSave: _toggleFavourite,
                  saved: _favourite,
                  onReport: _report,
                  onShare: _share,
                  onFlex: p.bnplEnabled ? _openFlex : null,
                ),
                const SizedBox(height: 12),
                _SellerCard(
                  product: p,
                  onOpenStore: () => openSeller(context, p.seller.slug),
                ),
                const SizedBox(height: 12),
                const _SafetyTips(),
                if (_similar.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const SectionHeader(title: 'Similar listings'),
                  const SizedBox(height: 10),
                  ProductMasonry(
                    items: _similar,
                    onOpen: (item) => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(slug: item.slug),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        product: p,
        available: available,
        isOwner: _isOwner,
        onContact: _openContactSheet,
        onBuy: _buyNow,
      ),
    );
  }
}

class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text('Home', style: TextStyle(fontSize: 12, color: Brand.muted)),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 3),
          child: Icon(
            Icons.chevron_right_rounded,
            size: 14,
            color: Brand.muted,
          ),
        ),
        Flexible(
          child: Text(
            category,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Brand.muted),
          ),
        ),
      ],
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({
    required this.product,
    required this.images,
    required this.index,
    required this.favourite,
    required this.busy,
    required this.onFavourite,
    required this.onIndex,
  });

  final ProductDetail product;
  final List<ProductImage> images;
  final int index;
  final bool favourite;
  final bool busy;
  final VoidCallback onFavourite;
  final ValueChanged<int> onIndex;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Color(0xE6000000)),
                if (images.isEmpty)
                  const AppImage(url: null)
                else
                  PageView.builder(
                    itemCount: images.length,
                    onPageChanged: onIndex,
                    itemBuilder: (context, i) => AppImage(
                      url: images[i].url,
                      placeholderUrl: images[i].thumbUrl,
                      fit: BoxFit.contain,
                    ),
                  ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (product.promotedTier == 'premium' &&
                          !product.seller.isPremium)
                        const _GalleryBadge(
                          label: 'Premium listing',
                          bg: Brand.brand700,
                        ),
                      if (product.promotedTier == 'top')
                        const _GalleryBadge(
                          label: 'TOP listing',
                          bg: Brand.accent500,
                          fg: Brand.ink,
                        ),
                      if (product.seller.isPremium)
                        const _GalleryBadge(
                          label: 'Premium',
                          bg: Brand.accent500,
                          fg: Brand.ink,
                        ),
                      if (isVerified(product.seller.verificationLevel))
                        const _GalleryBadge(
                          label: 'Verified',
                          bg: Color(0xF2FFFFFF),
                          fg: Brand.brand800,
                          icon: Icons.verified_rounded,
                        )
                      else
                        const _GalleryBadge(
                          label: 'Not verified',
                          bg: Brand.amber50,
                          fg: Brand.amber800,
                          icon: Icons.gpp_maybe_outlined,
                        ),
                    ],
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: busy ? null : onFavourite,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        child: busy
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Brand.brand600,
                                ),
                              )
                            : Icon(
                                favourite
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                size: 18,
                                color: favourite
                                    ? Brand.danger
                                    : Brand.ink.withValues(alpha: 0.7),
                              ),
                      ),
                    ),
                  ),
                ),
                if (images.length > 1) ...[
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _GalleryArrow(
                        icon: Icons.chevron_left_rounded,
                        onTap: () => onIndex(
                          (index - 1 + images.length) % images.length,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _GalleryArrow(
                        icon: Icons.chevron_right_rounded,
                        onTap: () => onIndex((index + 1) % images.length),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${index + 1}/${images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: images.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 4 / 3,
            ),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => onIndex(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: i == index ? Brand.brand600 : Colors.transparent,
                    width: 2,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Opacity(
                  opacity: i == index ? 1 : 0.75,
                  child: AppImage(url: images[i].thumbUrl),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GalleryBadge extends StatelessWidget {
  const _GalleryBadge({
    required this.label,
    required this.bg,
    this.fg = Colors.white,
    this.icon,
  });

  final String label;
  final Color bg;
  final Color fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryArrow extends StatelessWidget {
  const _GalleryArrow({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Material(
        color: Colors.white.withValues(alpha: 0.9),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 24, color: Brand.ink),
          ),
        ),
      ),
    );
  }
}

class _Article extends StatelessWidget {
  const _Article({
    required this.product,
    required this.showSpecs,
    required this.onToggleSpecs,
    required this.onMessage,
    this.onOffer,
    required this.onSave,
    required this.saved,
    required this.onReport,
    required this.onShare,
    this.onFlex,
  });

  final ProductDetail product;
  final bool showSpecs;
  final VoidCallback onToggleSpecs;
  final VoidCallback onMessage;
  final VoidCallback? onOffer;
  final VoidCallback onSave;
  final bool saved;
  final VoidCallback onReport;
  final VoidCallback onShare;
  final VoidCallback? onFlex;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Container(
      decoration: webCard(radius: 16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    if (p.isFeatured)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Brand.brand50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Promoted',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Brand.brand700,
                          ),
                        ),
                      ),
                    MetaText(
                      '${p.city}, ${p.state}',
                      icon: Icons.location_on_outlined,
                    ),
                    MetaText(
                      'Posted ${timeAgo(p.createdAt)}',
                      icon: Icons.calendar_today_outlined,
                    ),
                    MetaText(
                      '${p.viewsCount} views',
                      icon: Icons.visibility_outlined,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showSpecs) _SpecsGrid(product: p),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onToggleSpecs,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 30),
                    ),
                    iconAlignment: IconAlignment.end,
                    icon: Icon(
                      showSpecs
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 16,
                    ),
                    label: Text(
                      showSpecs ? 'Hide details' : 'Show details',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.storefront_outlined,
                      size: 19,
                      color: Brand.brand700,
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Store location',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    VerifiedBadge(level: p.seller.verificationLevel),
                  ],
                ),
                const SizedBox(height: 6),
                if (!isVerified(p.seller.verificationLevel)) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Brand.amber50,
                      border: Border.all(color: Brand.amber200),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      "This seller hasn't verified their identity yet, so their phone and WhatsApp are hidden. "
                      'Chat here and pay with Protected Checkout so your money is held until you receive the item.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Brand.amber900,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                MetaText(
                  '${p.seller.city ?? ''}${p.seller.city != null ? ', ' : ''}${p.seller.state ?? ''}',
                  icon: Icons.location_on_outlined,
                  size: 13,
                ),
                const SizedBox(height: 2),
                Text(
                  'Member since ${dateLabel(p.seller.memberSince)} · ${p.seller.completedSales} completed sales',
                  style: const TextStyle(fontSize: 13, color: Brand.muted),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () => openSeller(context, p.seller.slug),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Visit store',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Brand.brand700,
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 15,
                        color: Brand.brand700,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Description',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  p.description,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: Color(0xD90F1611),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: onShare,
                      style: TextButton.styleFrom(
                        foregroundColor: Brand.brand700,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 30),
                      ),
                      icon: const Icon(Icons.ios_share_rounded, size: 16),
                      label: const Text(
                        'Share',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (onFlex != null) ...[
                  FilledButton.icon(
                    onPressed: onFlex,
                    icon: const Icon(Icons.event_available_outlined, size: 18),
                    label: const Text('Pay small-small with Goods Flex'),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onMessage,
                        icon: const Icon(Icons.mode_comment_outlined, size: 17),
                        label: const Text(
                          'Chat with seller',
                          style: TextStyle(fontSize: 13.5),
                        ),
                      ),
                    ),
                    if (p.negotiable && onOffer != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onOffer,
                          icon: const Icon(Icons.handshake_outlined, size: 17),
                          label: const Text(
                            'Make an offer',
                            style: TextStyle(fontSize: 13.5),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onSave,
                        icon: Icon(
                          saved ? Icons.favorite : Icons.favorite_border,
                          size: 17,
                        ),
                        label: Text(
                          saved ? 'Saved' : 'Save',
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: onReport,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Brand.muted,
                      ),
                      icon: const Icon(Icons.flag_outlined, size: 16),
                      label: const Text(
                        'Report',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
                if (p.protectedCheckoutEnabled) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Brand.brand50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 16,
                          color: Brand.brand700,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'With Protected Checkout your payment is held by our licensed escrow partner and only released '
                            'to the seller after you confirm delivery.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.45,
                              color: Brand.brand900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecsGrid extends StatelessWidget {
  const _SpecsGrid({required this.product});

  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final specs = <(String, String)>[
      ('Condition', conditionLabel(p.condition)),
      if ((p.brand ?? '').isNotEmpty) ('Brand', p.brand!),
      if ((p.model ?? '').isNotEmpty) ('Model', p.model!),
      ('Category', p.category.name),
      (
        'Availability',
        p.quantity > 0 ? '${p.quantity} in stock' : 'Out of stock',
      ),
      (
        'Delivery',
        p.deliveryOptions.isEmpty
            ? 'Pickup only'
            : p.deliveryOptions
                  .map(
                    (o) =>
                        '${o.label}${o.fee != '0' && o.fee != '0.00' ? ' · ${money(o.fee)}' : ' · Free'}',
                  )
                  .join('\n'),
      ),
      (
        'Protected Checkout',
        p.protectedCheckoutEnabled ? 'Yes — escrow protected' : 'Not available',
      ),
      ('Goods Flex', p.bnplEnabled ? 'Available' : 'Not available'),
      ('Listed', dateLabel(p.createdAt)),
    ];
    return Column(
      children: [
        for (var i = 0; i < specs.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Spec(label: specs[i].$1, value: specs[i].$2),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: i + 1 < specs.length
                      ? _Spec(label: specs[i + 1].$1, value: specs[i + 1].$2)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Spec extends StatelessWidget {
  const _Spec({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Brand.muted,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.product, required this.onOpenStore});

  final ProductDetail product;
  final VoidCallback onOpenStore;

  @override
  Widget build(BuildContext context) {
    final s = product.seller;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: webCard(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SellerAvatar(
                name: s.storeName,
                logoUrl: s.logoUrl,
                size: 48,
                tintKey: s.slug,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.storeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: Brand.accent500,
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            '${s.ratingAvg} (${s.ratingCount} reviews) · ${s.completedSales} sales',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Brand.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onOpenStore,
                child: const Text('Visit store'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (s.isPremium) const PremiumBadge(),
              VerifiedBadge(level: s.verificationLevel),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Member since ${dateLabel(s.memberSince)} · ${s.city ?? ''}, ${s.state ?? ''}',
            style: const TextStyle(fontSize: 12, color: Brand.muted),
          ),
        ],
      ),
    );
  }
}

class _SafetyTips extends StatelessWidget {
  const _SafetyTips();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: webCard(radius: 16),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Safety tips',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 8),
          _Tip(
            'Never send money upfront — inspect the item before you pay.',
          ),
          _Tip('Inspect the item before confirming delivery.'),
          _Tip('Meet in a safe, public place for pickups.'),
          _Tip('Confirm the delivery fee and timeline with the seller.'),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  ', style: TextStyle(color: Brand.muted, fontSize: 13)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: Brand.muted,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.product,
    required this.available,
    required this.isOwner,
    required this.onContact,
    required this.onBuy,
  });

  final ProductDetail product;
  final bool available;
  final bool isOwner;
  final VoidCallback onContact;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Brand.line)),
      ),
      padding: EdgeInsets.fromLTRB(
        12,
        8,
        12,
        MediaQuery.paddingOf(context).bottom + 8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SlashedPrice(
                  price: product.price,
                  compareAtPrice: product.compareAtPrice,
                  discountPercent: product.discountPercent,
                  size: 18,
                ),
                Text(
                  product.negotiable ? 'Negotiable' : 'Fixed price',
                  style: const TextStyle(fontSize: 11, color: Brand.muted),
                ),
              ],
            ),
          ),
          if (isOwner)
            const OutlinedButton(onPressed: null, child: Text('Your listing'))
          else if (!available)
            const Text(
              'Unavailable',
              style: TextStyle(
                color: Brand.danger,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            )
          else ...[
            OutlinedButton(
              onPressed: onContact,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Text(
                'Chat / Offer',
                style: TextStyle(fontSize: 13.5),
              ),
            ),
            if (product.protectedCheckoutEnabled) ...[
              const SizedBox(width: 8),
              FilledButton(
                onPressed: onBuy,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: const Text(
                  'Buy safely',
                  style: TextStyle(fontSize: 13.5),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
