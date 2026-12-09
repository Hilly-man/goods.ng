import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../theme.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';

class _Listing {
  const _Listing({
    required this.card,
    required this.status,
    required this.views,
    required this.enquiries,
    required this.favourites,
    required this.quantity,
  });

  final ProductCard card;
  final String status;
  final int views;
  final int enquiries;
  final int favourites;
  final int quantity;

  factory _Listing.fromJson(Map<String, dynamic> json) => _Listing(
    card: ProductCard.fromJson(json),
    status: asString(json['status']) ?? 'active',
    views: asInt(json['views_count']),
    enquiries: asInt(json['enquiries_count']),
    favourites: asInt(json['favourites_count']),
    quantity: asInt(json['quantity'], 1),
  );
}

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen> {
  List<_Listing> _items = const [];
  bool _loading = true;
  String? _error;
  String _filter = 'all';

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
        '/seller/products',
        query: {'page_size': 50},
      );
      final page = PageResult.fromJson(data, _Listing.fromJson);
      if (mounted) {
        setState(() {
          _items = page.items;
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

  Future<void> _setStatus(_Listing listing, String status) async {
    try {
      await context.read<ApiClient>().post(
        '/seller/products/${listing.card.id}/status',
        body: {'status': status},
      );
      if (mounted) showSnack(context, 'Listing updated');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _bump(_Listing listing) async {
    try {
      await context.read<ApiClient>().post(
        '/seller/products/${listing.card.id}/bump',
      );
      if (mounted) showSnack(context, 'Listing bumped to the top');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _delete(_Listing listing) async {
    if (!await showConfirm(
      context,
      title: 'Delete listing?',
      message: 'This cannot be undone, but existing orders are not affected.',
      confirmLabel: 'Delete',
      destructive: true,
    )) {
      return;
    }
    if (!mounted) return;
    try {
      await context.read<ApiClient>().delete(
        '/seller/products/${listing.card.id}',
      );
      if (mounted) showSnack(context, 'Listing deleted');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  /// Price slash: the current price becomes the struck-through "was" price, the new one is shown in red.
  Future<void> _slashPrice(_Listing listing) async {
    final current =
        num.tryParse(listing.card.compareAtPrice ?? '') ??
        num.tryParse(listing.card.price) ??
        0;
    final controller = TextEditingController();
    final newPrice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Slash price'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Buyers will see ${money(current.toString())} crossed out next to your new price.',
              style: const TextStyle(fontSize: 13, color: Brand.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'New price (₦)',
                prefixText: '₦ ',
              ),
            ),
          ],
        ),
        actions: [
          if (listing.card.compareAtPrice != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'remove'),
              child: const Text('Remove slash'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newPrice == null || newPrice.isEmpty || !mounted) return;
    final Map<String, dynamic> body;
    if (newPrice == 'remove') {
      body = {'price': current.toString(), 'compare_at_price': null};
    } else {
      final value = num.tryParse(newPrice);
      if (value == null || value <= 0 || value >= current) {
        showSnack(
          context,
          'Enter a price below ${money(current.toString())}',
          error: true,
        );
        return;
      }
      body = {'price': newPrice, 'compare_at_price': current.toString()};
    }
    try {
      await context.read<ApiClient>().patch(
        '/seller/products/${listing.card.id}',
        body: body,
      );
      if (mounted) {
        showSnack(
          context,
          newPrice == 'remove' ? 'Price slash removed' : 'Price slashed',
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _showActions(_Listing listing) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: const Text('View listing'),
              onTap: () {
                Navigator.pop(context);
                openProduct(context, listing.card.slug);
              },
            ),
            if (listing.status == 'active')
              ListTile(
                leading: const Icon(Icons.pause_circle_outline_rounded),
                title: const Text('Unpublish'),
                onTap: () {
                  Navigator.pop(context);
                  _setStatus(listing, 'inactive');
                },
              )
            else
              ListTile(
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: const Text('Publish'),
                onTap: () {
                  Navigator.pop(context);
                  _setStatus(listing, 'active');
                },
              ),
            if (listing.status != 'sold')
              ListTile(
                leading: const Icon(Icons.check_circle_outline_rounded),
                title: const Text('Mark as sold'),
                onTap: () {
                  Navigator.pop(context);
                  _setStatus(listing, 'sold');
                },
              ),
            if (listing.status != 'sold')
              ListTile(
                leading: const Icon(Icons.local_offer_outlined),
                title: const Text('Slash price'),
                onTap: () {
                  Navigator.pop(context);
                  _slashPrice(listing);
                },
              ),
            ListTile(
              leading: const Icon(Icons.arrow_upward_rounded),
              title: const Text('Bump to top'),
              onTap: () {
                Navigator.pop(context);
                _bump(listing);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Brand.danger,
              ),
              title: const Text(
                'Delete',
                style: TextStyle(color: Brand.danger),
              ),
              onTap: () {
                Navigator.pop(context);
                _delete(listing);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My listings'),
        actions: [
          IconButton(
            onPressed: () async {
              await openCreateListing(context);
              _load();
            },
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading your listings…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return EmptyView(
        title: 'No listings yet',
        subtitle: 'Publish your first item and start selling on Goods.ng.',
        icon: Icons.add_box_outlined,
        actionLabel: 'Create a listing',
        onAction: () async {
          await openCreateListing(context);
          _load();
        },
      );
    }

    final visible = _filter == 'all'
        ? _items
        : _items.where((l) => l.status == _filter).toList();
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            children: [
              for (final entry in const {
                'all': 'All',
                'active': 'Active',
                'inactive': 'Paused',
                'sold': 'Sold',
              }.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(entry.value),
                    selected: _filter == entry.key,
                    onSelected: (_) => setState(() => _filter = entry.key),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: Brand.brand600,
            onRefresh: _load,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              itemCount: visible.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _ListingTile(
                listing: visible[i],
                onTap: () => _showActions(visible[i]),
                onOpen: () => openProduct(context, visible[i].card.slug),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ListingTile extends StatelessWidget {
  const _ListingTile({
    required this.listing,
    required this.onTap,
    required this.onOpen,
  });

  final _Listing listing;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  Color get _statusColor => switch (listing.status) {
    'active' => Brand.success,
    'sold' => Brand.premiumDark,
    _ => Brand.muted,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.line),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AppImage(
                url: listing.card.thumbUrl,
                width: 64,
                height: 64,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listing.card.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Flexible(
                      child: SlashedPrice(
                        price: listing.card.price,
                        compareAtPrice: listing.card.compareAtPrice,
                        discountPercent: listing.card.discountPercent,
                        size: 13,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        listing.status,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: _statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${listing.views} views · ${listing.favourites} saves · ${listing.enquiries} chats',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Brand.muted),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onTap,
            icon: const Icon(Icons.more_vert_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}
