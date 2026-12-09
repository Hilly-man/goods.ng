import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../screens/search_screen.dart';
import '../theme.dart';
import 'app_image.dart';

/// A home page promo banner, managed in Admin → Home banners (GET /banners).
class PromoBannerData {
  const PromoBannerData({
    required this.id,
    required this.title,
    required this.linkUrl,
    this.eyebrow,
    this.body,
    this.ctaLabel,
    this.theme = 'forest',
    this.imageUrl,
  });

  final String id;
  final String? eyebrow;
  final String title;
  final String? body;
  final String? ctaLabel;
  final String linkUrl;
  final String theme;
  final String? imageUrl;

  factory PromoBannerData.fromJson(Map<String, dynamic> json) =>
      PromoBannerData(
        id: json['id']?.toString() ?? '',
        eyebrow: json['eyebrow'] as String?,
        title: json['title']?.toString() ?? '',
        body: json['body'] as String?,
        ctaLabel: json['cta_label'] as String?,
        linkUrl: json['link_url']?.toString() ?? '/',
        theme: json['theme']?.toString() ?? 'forest',
        imageUrl: json['image_url'] as String?,
      );

  static List<PromoBannerData> listFrom(dynamic data) =>
      asMapList(data).map(PromoBannerData.fromJson).toList();

  /// Used only when the banners API can't be reached.
  static const fallback = [
    PromoBannerData(
      id: 'buyer-protection',
      eyebrow: 'Buyer Protection',
      title: 'Your money is safeguarded until you confirm delivery',
      body:
          'Pay with Goods.ng Protected Checkout. If the item doesn’t arrive or isn’t as described, we step in.',
      ctaLabel: 'Learn how it works',
      linkUrl: '/buyer-protection',
    ),
    PromoBannerData(
      id: 'goods-flex',
      eyebrow: 'Goods Flex',
      title: 'Buy now, pay in 3 or 6 monthly instalments',
      body:
          'Pay 40% today, then spread the 60% balance over 3 or 6 months at 3% per month, subject to approval.',
      ctaLabel: 'Check eligibility',
      linkUrl: '/flex/about',
      theme: 'lime',
    ),
  ];
}

/// Auto-advancing row of promo banners on the home screen.
class PromoBannerStrip extends StatefulWidget {
  const PromoBannerStrip({super.key, required this.banners});

  final List<PromoBannerData> banners;

  @override
  State<PromoBannerStrip> createState() => _PromoBannerStripState();
}

class _PromoBannerStripState extends State<PromoBannerStrip> {
  late final PageController _controller = PageController(
    viewportFraction: 0.88,
  );
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      final n = widget.banners.length;
      if (!_controller.hasClients || n < 2) return;
      _controller.animateToPage(
        (_page + 1) % n,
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
    if (widget.banners.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 158,
      child: PageView.builder(
        controller: _controller,
        itemCount: widget.banners.length,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: PromoBannerCard(
            banner: widget.banners[i],
            onTap: () => openBannerLink(context, widget.banners[i].linkUrl),
          ),
        ),
      ),
    );
  }
}

class PromoBannerCard extends StatelessWidget {
  const PromoBannerCard({super.key, required this.banner, required this.onTap});

  final PromoBannerData banner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = banner;
    final photo = (b.imageUrl ?? '').isNotEmpty;
    final lime = !photo && b.theme == 'lime';
    final light = !photo && b.theme == 'light';
    final text = (lime || light) ? Brand.ink : Colors.white;
    final bodyColor = photo
        ? Colors.white.withValues(alpha: 0.88)
        : lime
        ? Brand.ink.withValues(alpha: 0.75)
        : light
        ? Brand.muted
        : const Color(0xCCFFFFFF);
    final eyebrowColor = photo
        ? Brand.accent400
        : lime
        ? Brand.brand800
        : light
        ? Brand.brand700
        : Brand.accent400;
    final watermark = b.linkUrl.startsWith('/buyer-protection')
        ? Icons.verified_user_rounded
        : b.linkUrl.startsWith('/flex')
        ? Icons.account_balance_wallet_rounded
        : Icons.local_offer_rounded;

    final content = Column(
      mainAxisAlignment: photo
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((b.eyebrow ?? '').isNotEmpty) ...[
          Text(
            b.eyebrow!.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: eyebrowColor,
            ),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          b.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.2,
            color: text,
          ),
        ),
        if ((b.body ?? '').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            b.body!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, height: 1.35, color: bodyColor),
          ),
        ],
        if ((b.ctaLabel ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Flexible(
                child: Text(
                  b.ctaLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: text,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.arrow_forward_rounded, size: 15, color: text),
            ],
          ),
        ],
      ],
    );

    return Semantics(
      button: true,
      label: [b.eyebrow, b.title, b.ctaLabel].whereType<String>().join('. '),
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              color: light ? Colors.white : null,
              border: light ? Border.all(color: Brand.line) : null,
              borderRadius: BorderRadius.circular(16),
              gradient: photo || light
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: lime
                          ? const [Brand.accent400, Brand.accent500]
                          : const [Brand.brand700, Brand.brand900],
                    ),
            ),
            child: InkWell(
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photo) ...[
                    AppImage(url: b.imageUrl),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0xD9000000), Color(0x33000000)],
                        ),
                      ),
                    ),
                  ] else
                    Positioned(
                      right: -30,
                      top: -30,
                      child: Icon(
                        watermark,
                        size: 96,
                        color: (text == Colors.white
                            ? Colors.white.withValues(alpha: 0.08)
                            : Brand.ink.withValues(alpha: 0.08)),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: content,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens a banner link in the app where there is a matching screen, otherwise in the browser.
Future<void> openBannerLink(BuildContext context, String link) async {
  final uri = Uri.tryParse(link);
  if (uri == null) return;
  if (!link.startsWith('https://')) {
    final seg = uri.pathSegments;
    final q = uri.queryParameters;
    if (uri.path == '/buyer-protection') {
      _info(
        context,
        'Buyer Protection',
        'Protected Checkout holds your payment with our licensed escrow partner until you confirm delivery. '
            'If the item does not arrive or is not as described, open a dispute and our team will step in.',
      );
      return;
    }
    if (seg.isNotEmpty && seg.first == 'flex' && seg.length <= 2) {
      _info(
        context,
        'Goods Flex',
        'Buy now and pay in 3 or 6 monthly instalments. Pay 40% today, then spread the balance at 3% per month. '
            'Financing is provided by our licensed lending partner and is subject to approval.',
      );
      return;
    }
    if (uri.path == '/search' || (seg.length == 2 && seg.first == 'c')) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SearchScreen(
            initialQuery: q['q'] ?? '',
            initialCategory: seg.length == 2 ? seg[1] : q['category'],
            initialState: q['state'],
            initialCity: q['city'],
            initialSort: q['sort'] ?? 'relevance',
          ),
        ),
      );
      return;
    }
    if (seg.length == 2 && seg.first == 'item') {
      return openProduct(context, seg[1]);
    }
    if (seg.length == 2 && seg.first == 'store') {
      return openSeller(context, seg[1]);
    }
  }
  await launchUrl(
    Uri.parse(AppConfig.webUrl(link)),
    mode: LaunchMode.externalApplication,
  );
}

void _info(BuildContext context, String title, String body) {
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
