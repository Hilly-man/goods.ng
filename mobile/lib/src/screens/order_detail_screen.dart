import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.justPlaced = false,
  });

  final String orderId;
  final bool justPlaced;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Order? _order;
  bool _loading = true;
  bool _acting = false;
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
    try {
      final data = await context.read<ApiClient>().getJson(
        '/orders/${widget.orderId}',
      );
      if (!mounted) return;
      setState(() {
        _order = Order.fromJson(data);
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

  Future<void> _apply(dynamic response) async {
    if (response is Map && response['status'] != null) {
      setState(() => _order = Order.fromJson(asMap(response)));
    } else {
      await _load();
    }
  }

  Future<void> _run(String action) async {
    final order = _order;
    if (order == null || _acting) return;
    final api = context.read<ApiClient>();
    setState(() => _acting = true);
    try {
      switch (action) {
        case 'pay':
          final data = await api.post('/orders/${order.id}/retry-payment');
          final url = asMap(data)['authorization_url']?.toString();
          if (url != null && url.isNotEmpty) {
            final uri = Uri.tryParse(url);
            if (uri != null) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          }
          if (mounted) {
            showSnack(context, 'Complete the payment, then pull to refresh.');
          }
          break;
        case 'cancel':
          if (!await showConfirm(
            context,
            title: 'Cancel order?',
            message: 'The order will be cancelled.',
            confirmLabel: 'Cancel order',
            destructive: true,
          )) {
            return;
          }
          final response = await api.post(
            '/orders/${order.id}/cancel',
            body: {'reason': 'Changed my mind'},
          );
          await _apply(response);
          if (mounted) showSnack(context, 'Order cancelled');
          break;
        case 'confirm':
          if (!await showConfirm(
            context,
            title: 'Confirm delivery?',
            message:
                'This releases the seller\'s payment. Only confirm once you have received the item.',
          )) {
            return;
          }
          final response = await api.post('/orders/${order.id}/confirm');
          await _apply(response);
          if (mounted) showSnack(context, 'Delivery confirmed. Thanks!');
          break;
        case 'accept':
          final response = await api.post('/orders/${order.id}/accept');
          await _apply(response);
          if (mounted) showSnack(context, 'Order accepted');
          break;
        case 'decline':
          final reason = await _promptText(
            'Decline order',
            'Reason (optional)',
            'Decline',
          );
          if (reason == null) return;
          final response = await api.post(
            '/orders/${order.id}/decline',
            body: {'reason': reason.isEmpty ? 'Unable to fulfil' : reason},
          );
          await _apply(response);
          if (mounted) showSnack(context, 'Order declined');
          break;
        case 'dispatch':
          final data = await _dispatchDialog();
          if (data == null) return;
          final response = await api.post(
            '/orders/${order.id}/dispatch',
            body: data,
          );
          await _apply(response);
          if (mounted) showSnack(context, 'Marked as dispatched');
          break;
        case 'delivery_update':
          final note = await _promptText(
            'Delivery update',
            'What is the latest update?',
            'Save',
          );
          if (note == null || note.trim().length < 3) return;
          final response = await api.post(
            '/orders/${order.id}/delivery-update',
            body: {'note': note.trim()},
          );
          await _apply(response);
          break;
        case 'mark_delivered':
          final data = await _deliveredDialog();
          if (data == null) return;
          final response = await api.post(
            '/orders/${order.id}/delivered',
            body: data,
          );
          await _apply(response);
          if (mounted) showSnack(context, 'Marked as delivered');
          break;
        case 'dispute':
          final data = await _disputeDialog();
          if (data == null) return;
          final response = await api.post(
            '/orders/${order.id}/disputes',
            body: data,
          );
          await _apply(response);
          if (mounted) {
            showSnack(context, 'Dispute opened. Our team will review it.');
          }
          break;
        case 'review':
          final data = await _reviewDialog();
          if (data == null) return;
          await api.post('/reviews', body: {'order_id': order.id, ...data});
          if (mounted) showSnack(context, 'Thanks for your review!');
          break;
        case 'complaint':
          final note = await _promptText(
            'Report a problem',
            'Describe the issue (at least 20 characters)',
            'Submit',
          );
          if (note == null || note.trim().length < 20) return;
          await api.post(
            '/orders/${order.id}/complaints',
            body: {'description': note.trim()},
          );
          if (mounted) {
            showSnack(
              context,
              'Complaint submitted. The seller payout is on hold.',
            );
          }
          break;
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<String?> _promptText(
    String title,
    String hint,
    String confirmLabel,
  ) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<Map<String, dynamic>?> _dispatchDialog() async {
    final carrier = TextEditingController();
    final tracking = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Dispatch order',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: carrier,
                decoration: const InputDecoration(labelText: 'Carrier / rider'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tracking,
                decoration: const InputDecoration(
                  labelText: 'Tracking reference',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notes,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              if (carrier.text.trim().isNotEmpty)
                'carrier': carrier.text.trim(),
              if (tracking.text.trim().isNotEmpty)
                'tracking_reference': tracking.text.trim(),
              if (notes.text.trim().isNotEmpty) 'notes': notes.text.trim(),
            }),
            style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
            child: const Text('Dispatch'),
          ),
        ],
      ),
    );
    carrier.dispose();
    tracking.dispose();
    notes.dispose();
    return result;
  }

  Future<Map<String, dynamic>?> _deliveredDialog() async {
    final pin = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Mark as delivered',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: pin,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Buyer PIN (if provided)',
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notes,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              if (pin.text.trim().isNotEmpty) 'pin': pin.text.trim(),
              if (notes.text.trim().isNotEmpty) 'notes': notes.text.trim(),
            }),
            style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    pin.dispose();
    notes.dispose();
    return result;
  }

  Future<Map<String, dynamic>?> _disputeDialog() async {
    const reasons = {
      'not_received': 'Item not received',
      'not_as_described': 'Not as described',
      'damaged': 'Damaged',
      'wrong_item': 'Wrong item',
      'other': 'Other',
    };
    var reason = 'not_received';
    final description = TextEditingController();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text(
            'Open a dispute',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: reason,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: reasons.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setDialogState(() => reason = v ?? reason),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: description,
                  maxLines: 4,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Describe the issue',
                    counterText: '',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (description.text.trim().length < 20) return;
                Navigator.pop(context, {
                  'reason': reason,
                  'description': description.text.trim(),
                });
              },
              style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    description.dispose();
    return result;
  }

  Future<Map<String, dynamic>?> _reviewDialog() async {
    var rating = 5;
    final comment = TextEditingController();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text(
            'Rate this order',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  return IconButton(
                    onPressed: () => setDialogState(() => rating = i + 1),
                    icon: Icon(
                      i < rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Brand.premium,
                      size: 30,
                    ),
                  );
                }),
              ),
              TextField(
                controller: comment,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Comment (optional)',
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
              onPressed: () => Navigator.pop(context, {
                'rating': rating,
                if (comment.text.trim().isNotEmpty)
                  'comment': comment.text.trim(),
              }),
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    comment.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order details')),
      body: _loading
          ? const LoadingView(message: 'Loading order…')
          : _error != null
          ? ErrorView(message: _error!, onRetry: _load)
          : RefreshIndicator(
              color: Brand.brand600,
              onRefresh: _load,
              child: _content(_order!),
            ),
      bottomNavigationBar: _order == null ? null : _actionBar(_order!),
    );
  }

  Widget _content(Order order) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _StatusHeader(order: order),
        if (widget.justPlaced && order.status == 'pending_payment') ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFF0DCA6)),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: Brand.premiumDark,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Your order is reserved. Complete payment to notify the seller.',
                    style: TextStyle(fontSize: 12, color: Brand.premiumDark),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (order.deliveryPin != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Brand.brand800,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.pin_outlined, color: Brand.accent500),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Delivery PIN',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        order.deliveryPin!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 6,
                        ),
                      ),
                      const Text(
                        'Share only with the courier at handover.',
                        style: TextStyle(color: Colors.white60, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: order.deliveryPin!));
                    showSnack(context, 'PIN copied');
                  },
                  icon: const Icon(
                    Icons.copy_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        _Card(
          title: 'Items',
          child: Column(
            children: order.items.map((item) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: AppImage(
                        url: item.imageUrl,
                        width: 52,
                        height: 52,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${money(item.unitPrice)} × ${item.quantity}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Brand.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      money(item.lineTotal),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        _Card(
          title: 'Payment summary',
          child: Column(
            children: [
              _Row(label: 'Subtotal', value: money(order.subtotal)),
              _Row(label: 'Delivery', value: money(order.deliveryFee)),
              _Row(
                label: 'Buyer protection',
                value: money(order.protectionFee),
              ),
              const Divider(height: 18),
              _Row(label: 'Total', value: money(order.total), bold: true),
              if (order.paymentStatus != null) ...[
                const SizedBox(height: 6),
                _Row(
                  label: 'Payment status',
                  value: order.paymentStatus!.replaceAll('_', ' '),
                ),
              ],
            ],
          ),
        ),
        if (order.deliveryStatus != null || order.deliveryAddress != null) ...[
          const SizedBox(height: 12),
          _Card(
            title: 'Delivery',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (order.deliveryStatus != null)
                  _Row(
                    label: 'Status',
                    value: order.deliveryStatus!.replaceAll('_', ' '),
                  ),
                if (order.trackingReference != null &&
                    order.trackingReference!.isNotEmpty)
                  _Row(label: 'Tracking', value: order.trackingReference!),
                if (order.deliveryAddress != null &&
                    order.deliveryAddress!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      order.deliveryAddress!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Brand.muted,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (order.escrowTimeline.isNotEmpty) ...[
          const SizedBox(height: 12),
          _Card(
            title: 'Order timeline',
            child: Column(
              children: order.escrowTimeline.reversed.map((event) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: const BoxDecoration(
                          color: Brand.brand500,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (event.to ?? event.from ?? '').replaceAll(
                                '_',
                                ' ',
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (event.note != null && event.note!.isNotEmpty)
                              Text(
                                event.note!,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Brand.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        dateLabel(event.at),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Brand.muted,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        if (order.cancellationReason != null) ...[
          const SizedBox(height: 12),
          _Card(
            title: 'Cancellation',
            child: Text(
              order.cancellationReason!,
              style: const TextStyle(
                fontSize: 12.5,
                color: Brand.muted,
                height: 1.4,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'Order ${order.orderNumber} · ${dateLabel(order.createdAt)}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10.5, color: Brand.muted),
        ),
      ],
    );
  }

  Widget? _actionBar(Order order) {
    if (order.actions.isEmpty) return null;
    final labels = <String, String>{
      'pay': 'Pay now',
      'cancel': 'Cancel order',
      'confirm': 'Confirm delivery',
      'accept': 'Accept order',
      'decline': 'Decline',
      'dispatch': 'Dispatch',
      'delivery_update': 'Add update',
      'mark_delivered': 'Mark delivered',
      'dispute': 'Open dispute',
      'review': 'Leave review',
      'complaint': 'Report problem',
    };
    final primary = order.actions.first;
    final rest = order.actions.skip(1).toList();
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Brand.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (rest.isNotEmpty)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: rest
                        .map(
                          (action) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: OutlinedButton(
                              onPressed: _acting ? null : () => _run(action),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                              ),
                              child: Text(labels[action] ?? action),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              if (rest.isNotEmpty) const SizedBox(height: 8),
              FilledButton(
                onPressed: _acting ? null : () => _run(primary),
                child: _acting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(labels[primary] ?? primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.order});

  final Order order;

  String get _description => switch (order.status) {
    'pending_payment' => 'Waiting for your payment to be completed.',
    'awaiting_seller' =>
      'The seller has been notified and needs to accept your order.',
    'processing' => 'The seller is preparing your item for dispatch.',
    'dispatched' =>
      'Your item is on the way. Track it in the delivery section.',
    'delivered' => 'Delivered — please confirm to release payment.',
    'awaiting_buyer_confirmation' => 'Please confirm you received the item.',
    'completed' => 'Order completed. Payment released to the seller.',
    'cancelled' => 'This order was cancelled.',
    'refunded' => 'This order was refunded.',
    'disputed' => 'A dispute is open and our team is reviewing it.',
    _ => 'Order status updated.',
  };

  (Color, Color) get _badgeColors => switch (order.status) {
    'completed' => (Brand.brand50, Brand.brand800),
    'disputed' => (const Color(0xFFFEF2F2), const Color(0xFFB91C1C)),
    'pending_payment' ||
    'awaiting_buyer_confirmation' ||
    'refund_pending' => (Brand.amber50, Brand.amber800),
    'cancelled' || 'refunded' => (const Color(0xFFF3F4F6), Brand.muted),
    _ => (Brand.sky50, Brand.sky700),
  };

  int get _step => switch (order.status) {
    'pending_payment' => 0,
    'payment_confirmed' || 'funds_safeguarded' || 'awaiting_seller' => 1,
    'processing' => 2,
    'dispatched' => 3,
    'delivered' || 'awaiting_buyer_confirmation' => 4,
    'completed' => 6,
    _ => -1,
  };

  @override
  Widget build(BuildContext context) {
    const steps = [
      'Paid',
      'Accepted',
      'Preparing',
      'Dispatched',
      'Delivered',
      'Completed',
    ];
    final colors = _badgeColors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: webCard(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.$1,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.$2.withValues(alpha: 0.2)),
                ),
                child: Text(
                  orderStatusLabel(order.status),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.$2,
                  ),
                ),
              ),
              const Spacer(),
              PriceText(order.total, size: 20),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            order.role == 'seller'
                ? 'Selling to ${order.buyerName}'
                : 'Buying from ${order.sellerName}',
            style: const TextStyle(fontSize: 12.5, color: Brand.muted),
          ),
          if (_step >= 0) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: i < _step ? Brand.brand600 : Brand.line,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _step >= steps.length
                  ? 'All ${steps.length} steps done · Completed'
                  : '$_step of ${steps.length} done · Next: ${steps[_step]}',
              style: const TextStyle(fontSize: 11.5, color: Brand.muted),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            _description,
            style: const TextStyle(
              fontSize: 12.5,
              color: Brand.muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Order ${order.orderNumber} · ${dateLabel(order.createdAt)}',
            style: const TextStyle(fontSize: 11, color: Brand.muted),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: bold ? Brand.ink : Brand.muted,
            ),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: bold ? 15 : 12.5,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
