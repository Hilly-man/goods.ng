import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import 'app_image.dart';
import 'common.dart';

/// Toggles a listing favourite. Returns the new state, or null when not possible.
Future<bool?> toggleFavourite(BuildContext context, ProductCard product) async {
  final auth = context.read<AuthController>();
  final api = context.read<ApiClient>();
  if (!auth.isLoggedIn) {
    showSnack(context, 'Sign in to save listings');
    return null;
  }
  try {
    if (product.isFavourite) {
      await api.delete('/products/${product.id}/favourite');
      return false;
    }
    await api.post('/products/${product.id}/favourite');
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
    return null;
  }
}

class ListingViewController extends ChangeNotifier {
  bool _list = false;
  bool get isList => _list;
  void toggle() {
    _list = !_list;
    notifyListeners();
  }
}

/// Height ÷ width for a card photo, clamped like the web's Jiji-style cards.
double productCardRatio(ProductCard p) {
  if (p.imageWidth == null || p.imageHeight == null || p.imageWidth == 0) {
    return 0.75;
  }
  final ratio = p.imageHeight! / p.imageWidth!;
  return ratio.clamp(0.7, 1.35);
}

/// Web-style product card (price first, 4:3 or masonry photo, canvas chips).
class ProductGridCard extends StatefulWidget {
  const ProductGridCard({
    super.key,
    required this.product,
    required this.onTap,
    this.showFavourite = true,
    this.compact = false,
    this.masonry = true,
  });

  final ProductCard product;
  final VoidCallback onTap;
  final bool showFavourite;
  final bool compact;
  final bool masonry;

  @override
  State<ProductGridCard> createState() => _ProductGridCardState();
}

class _ProductGridCardState extends State<ProductGridCard> {
  late bool _favourite = widget.product.isFavourite;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final compact = widget.compact;
    final imageAspect = 1 / (widget.masonry ? productCardRatio(p) : 0.75);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: webCard(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: imageAspect,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(url: p.thumbUrl, fit: BoxFit.cover),
                    if (!(widget.masonry && !compact) &&
                        !isVerified(p.seller.verificationLevel))
                      const Positioned(
                        left: 6,
                        bottom: 6,
                        child: VerifiedBadge(compact: true),
                      ),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          if (p.sponsored)
                            const _Badge(
                              label: 'Sponsored',
                              bg: Color(0xB818251D),
                              fg: Colors.white,
                            ),
                          if (p.promotedTier == 'premium')
                            const _Badge(
                              label: 'Premium',
                              bg: Brand.brand700,
                              fg: Colors.white,
                            )
                          else if (p.promotedTier == 'top')
                            const _Badge(
                              label: 'TOP',
                              bg: Brand.accent500,
                              fg: Brand.ink,
                            )
                          else if (p.isFeatured)
                            const _Badge(
                              label: 'Featured',
                              bg: Brand.accent500,
                              fg: Brand.ink,
                            ),
                          if (p.bnplEnabled)
                            const _Badge(
                              label: 'Flex',
                              bg: Color(0xF2FFFFFF),
                              fg: Brand.brand800,
                            ),
                        ],
                      ),
                    ),
                    if (p.imageCount > 1)
                      Positioned(
                        left: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.photo_library_outlined,
                                size: 11,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${p.imageCount}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (widget.showFavourite)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: _HeartButton(
                          selected: _favourite,
                          busy: _saving,
                          small: compact,
                          onPressed: () async {
                            setState(() => _saving = true);
                            final next = await toggleFavourite(
                              context,
                              p.copyWith(isFavourite: _favourite),
                            );
                            if (mounted) {
                              setState(() {
                                _saving = false;
                                if (next != null) _favourite = next;
                              });
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.all(compact ? 8 : 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SlashedPrice(
                      price: p.price,
                      compareAtPrice: p.compareAtPrice,
                      discountPercent: p.discountPercent,
                      size: compact ? 13 : 15,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      p.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 12 : 13,
                        height: 1.3,
                        color: Brand.ink,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    if (widget.masonry && (p.snippet ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        p.snippet!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: Brand.muted,
                        ),
                      ),
                    ],
                    // Fixed-height grids get the "Not verified" label on the photo instead (no extra height).
                    if (!compact &&
                        (widget.masonry ||
                            isVerified(p.seller.verificationLevel) ||
                            p.seller.isPremium)) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          ConditionTag(p.condition),
                          if (p.negotiable)
                            const ConditionTag('', extra: 'Negotiable'),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: Brand.muted,
                        ),
                        const SizedBox(width: 1),
                        Expanded(
                          child: Text(
                            '${p.city}, ${p.state}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Brand.muted,
                            ),
                          ),
                        ),
                        if (!compact)
                          Text(
                            timeAgo(p.createdAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Brand.muted,
                            ),
                          ),
                      ],
                    ),
                    if (!compact) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        children: [
                          if (p.seller.isPremium)
                            const PremiumBadge(compact: true),
                          VerifiedBadge(
                            level: p.seller.verificationLevel,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeartButton extends StatelessWidget {
  const _HeartButton({
    required this.selected,
    required this.onPressed,
    this.small = false,
    this.busy = false,
  });

  final bool selected;
  final VoidCallback onPressed;
  final bool small;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.9),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: busy ? null : onPressed,
        customBorder: const CircleBorder(),
        child: Container(
          width: small ? 28 : 32,
          height: small ? 28 : 32,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: busy
              ? SizedBox(
                  width: small ? 12 : 14,
                  height: small ? 12 : 14,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Brand.brand600,
                  ),
                )
              : Icon(
                  selected ? Icons.favorite : Icons.favorite_border,
                  size: small ? 14 : 16,
                  color: selected
                      ? Brand.danger
                      : Brand.ink.withValues(alpha: 0.7),
                ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// List-style row used when the grid/list toggle is switched to list.
class ProductRow extends StatefulWidget {
  const ProductRow({super.key, required this.product, required this.onTap});

  final ProductCard product;
  final VoidCallback onTap;

  @override
  State<ProductRow> createState() => _ProductRowState();
}

class _ProductRowState extends State<ProductRow> {
  late bool _favourite = widget.product.isFavourite;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 160,
          decoration: webCard(),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              SizedBox(
                width: 128,
                height: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(url: p.thumbUrl),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Wrap(
                        spacing: 4,
                        children: [
                          if (p.sponsored)
                            const _Badge(
                              label: 'Sponsored',
                              bg: Color(0xB818251D),
                              fg: Colors.white,
                            ),
                          if (p.isFeatured)
                            const _Badge(
                              label: 'Featured',
                              bg: Brand.accent500,
                              fg: Brand.ink,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SlashedPrice(
                              price: p.price,
                              compareAtPrice: p.compareAtPrice,
                              discountPercent: p.discountPercent,
                              size: 18,
                            ),
                          ),
                          _HeartButton(
                            selected: _favourite,
                            onPressed: () async {
                              final next = await toggleFavourite(
                                context,
                                p.copyWith(isFavourite: _favourite),
                              );
                              if (mounted && next != null) {
                                setState(() => _favourite = next);
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        p.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.3,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: Brand.muted,
                          ),
                          Expanded(
                            child: Text(
                              '${p.city}, ${p.state} · ${timeAgo(p.createdAt)}',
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
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          ConditionTag(p.condition),
                          const SizedBox(width: 4),
                          if (p.bnplEnabled)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Brand.accent500.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Goods Flex',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Brand.brand800,
                                ),
                              ),
                            ),
                          const Spacer(),
                          VerifiedBadge(
                            level: p.seller.verificationLevel,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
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

/// Web-style seller tile used in the home "Verified sellers" rail.
class SellerRailCard extends StatelessWidget {
  const SellerRailCard({super.key, required this.seller, required this.onTap});

  final SellerCard seller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: webCard(),
          child: Row(
            children: [
              SellerAvatar(
                name: seller.storeName,
                logoUrl: seller.logoUrl,
                size: 48,
                tintKey: seller.slug,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            seller.storeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (seller.isPremium) ...[
                          const SizedBox(width: 4),
                          const PremiumBadge(compact: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 13,
                          color: Brand.accent500,
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            '${seller.ratingAvg} · ${seller.completedSales} sales',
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
                    const SizedBox(height: 4),
                    VerifiedBadge(
                      level: seller.verificationLevel,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two-column masonry like the web's ProductGrid (2 columns on phones).
class ProductMasonry extends StatelessWidget {
  const ProductMasonry({
    super.key,
    required this.items,
    required this.onOpen,
    this.view = false,
  });

  final List<ProductCard> items;
  final void Function(ProductCard) onOpen;
  final bool view;

  double _estimate(ProductCard p) {
    var h = productCardRatio(p) + 0.9;
    if ((p.snippet ?? '').isNotEmpty) h += 0.2;
    if (p.title.length > 38) h += 0.1;
    return h;
  }

  @override
  Widget build(BuildContext context) {
    if (view) {
      return Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            ProductRow(product: items[i], onTap: () => onOpen(items[i])),
          ],
        ],
      );
    }

    final columns = List.generate(2, (_) => <ProductCard>[]);
    final heights = List.filled(2, 0.0);
    for (final product in items) {
      final index = heights[0] <= heights[1] ? 0 : 1;
      columns[index].add(product);
      heights[index] += _estimate(product);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            children: [
              for (var i = 0; i < columns[0].length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                ProductGridCard(
                  product: columns[0][i],
                  onTap: () => onOpen(columns[0][i]),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            children: [
              for (var i = 0; i < columns[1].length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                ProductGridCard(
                  product: columns[1][i],
                  onTap: () => onOpen(columns[1][i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
