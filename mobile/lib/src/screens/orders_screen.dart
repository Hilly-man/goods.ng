import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.seller = false});

  final bool seller;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const _tabs = [
    ('', 'All'),
    ('pending_payment', 'Unpaid'),
    ('awaiting_buyer_confirmation', 'To confirm'),
    ('disputed', 'Disputed'),
    ('completed', 'Completed'),
  ];

  String _status = '';
  List<Order> _orders = const [];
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
        widget.seller ? '/seller/orders' : '/orders',
        query: {'page_size': 50, 'status': _status.isEmpty ? null : _status},
      );
      final page = PageResult.fromJson(data, Order.fromJson);
      if (mounted) {
        setState(() {
          _orders = page.items;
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
      appBar: AppBar(
        title: Text(widget.seller ? 'Seller orders' : 'My orders'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: Colors.white,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    for (final tab in _tabs)
                      InkWell(
                        onTap: () {
                          setState(() => _status = tab.$1);
                          _load();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: _status == tab.$1
                                    ? Brand.brand700
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                          ),
                          child: Text(
                            tab.$2,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: _status == tab.$1
                                  ? Brand.brand800
                                  : Brand.muted,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading orders…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_orders.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            decoration: webCard(),
            child: EmptyView(
              title: 'No orders here',
              subtitle: widget.seller
                  ? 'Protected orders from buyers will appear here.'
                  : 'Orders you place with Protected Checkout will appear here.',
              icon: Icons.inventory_2_outlined,
            ),
          ),
        ],
      );
    }
    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            decoration: webCard(),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < _orders.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 76),
                  _OrderTile(
                    order: _orders[i],
                    seller: widget.seller,
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              OrderDetailScreen(orderId: _orders[i].id),
                        ),
                      );
                      _load();
                    },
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

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.order,
    required this.onTap,
    this.seller = false,
  });

  final Order order;
  final VoidCallback onTap;
  final bool seller;

  @override
  Widget build(BuildContext context) {
    final first = order.items.isNotEmpty ? order.items.first : null;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AppImage(url: first?.imageUrl, width: 56, height: 56),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    first?.title ?? 'Order',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${order.orderNumber} · ${dateLabel(order.createdAt).split(',').first} · '
                    '${seller ? order.buyerName : order.sellerName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Brand.muted),
                  ),
                  const SizedBox(height: 2),
                  PriceText(order.total, size: 14),
                ],
              ),
            ),
            const SizedBox(width: 6),
            _StatusBadge(status: order.status),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  String get _label => switch (status) {
    'pending_payment' => 'Awaiting payment',
    'payment_confirmed' => 'Payment confirmed',
    'funds_safeguarded' => 'Funds safeguarded',
    'awaiting_seller' => 'Awaiting seller',
    'processing' => 'Processing',
    'dispatched' => 'Dispatched',
    'delivered' => 'Delivered',
    'awaiting_buyer_confirmation' => 'Awaiting confirmation',
    'completed' => 'Completed',
    'disputed' => 'Disputed',
    'refund_pending' => 'Refund pending',
    'refunded' => 'Refunded',
    'cancelled' => 'Cancelled',
    _ => status.replaceAll('_', ' '),
  };

  (Color, Color) get _colors => switch (status) {
    'completed' => (Brand.brand50, Brand.brand800),
    'disputed' => (const Color(0xFFFEF2F2), const Color(0xFFB91C1C)),
    'pending_payment' ||
    'awaiting_buyer_confirmation' ||
    'refund_pending' => (Brand.amber50, Brand.amber800),
    'cancelled' || 'refunded' => (const Color(0xFFF3F4F6), Brand.muted),
    _ => (Brand.sky50, Brand.sky700),
  };

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.$2.withValues(alpha: 0.2)),
      ),
      child: Text(
        _label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: colors.$2,
        ),
      ),
    );
  }
}
