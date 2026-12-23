import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../chat_screen.dart';
import 'seller_common.dart';
import '../../state/features_controller.dart';
import '../../widgets/coming_soon.dart';

class SellerOffersScreen extends StatefulWidget {
  const SellerOffersScreen({super.key});

  @override
  State<SellerOffersScreen> createState() => _SellerOffersScreenState();
}

class _SellerOffersScreenState extends State<SellerOffersScreen> {
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (context.read<FeaturesController>().comingSoon('checkout')) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().get(
        '/negotiations',
        query: {'role': 'seller', 'limit': 50},
      );
      if (mounted) {
        setState(() {
          _items = asMapList(data);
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

  Future<void> _respond(Map<String, dynamic> negotiation, String action) async {
    final offers = asMapList(negotiation['offers']);
    final pending = offers
        .where((o) => asString(o['status']) == 'pending')
        .toList();
    if (pending.isEmpty) return;
    String? amount;
    if (action == 'counter') {
      final controller = TextEditingController();
      amount = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Counter offer'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Your counter (₦)',
              prefixText: '₦ ',
              helperText: 'Current offer: ${money(pending.first['amount'])}',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Send'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (amount == null || amount.isEmpty || !mounted) return;
    }
    try {
      await context.read<ApiClient>().post(
        '/negotiations/${negotiation['id']}/respond',
        body: {
          'offer_id': pending.first['id'],
          'action': action,
          'amount': ?amount,
        },
      );
      if (mounted) {
        showSnack(
          context,
          'Offer ${action == 'accept'
              ? 'accepted'
              : action == 'decline'
              ? 'declined'
              : 'sent'}',
        );
      }
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _withdraw(Map<String, dynamic> negotiation) async {
    try {
      await context.read<ApiClient>().post(
        '/negotiations/${negotiation['id']}/withdraw',
      );
      if (mounted) showSnack(context, 'Offer withdrawn');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<FeaturesController>().comingSoon('checkout')) {
      return const ComingSoonScreen(title: 'Offers', feature: 'checkout');
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Offers')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading offers…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return const EmptyView(
        title: 'No offers yet',
        subtitle:
            'When buyers make an offer on your listings it will appear here.',
        icon: Icons.handshake_outlined,
      );
    }
    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final n = _items[i];
          final product = asMap(n['product']);
          final offers = asMapList(n['offers']);
          final pending = offers
              .where((o) => asString(o['status']) == 'pending')
              .toList();
          final yourTurn = asBool(n['your_turn']);
          final status = asString(n['status']) ?? 'open';
          final conversationId = asString(n['conversation_id']);
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: webCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: AppImage(
                        url: asString(product['thumb_url']),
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
                            asString(product['title']) ?? 'Listing',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Listed ${money(n['listed_price'])}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Brand.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusPill(
                      label: negotiationStatusLabel(status),
                      tone: status == 'accepted'
                          ? 'good'
                          : status == 'open'
                          ? 'info'
                          : status == 'declined' || status == 'expired'
                          ? 'bad'
                          : 'neutral',
                    ),
                  ],
                ),
                if (offers.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Brand.brand50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final offer in offers.reversed.take(2))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Text(
                                  asString(offer['made_by']) == 'seller'
                                      ? 'You'
                                      : 'Buyer',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Brand.muted,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  money(offer['amount']),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  asString(offer['status']) ?? '',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Brand.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (yourTurn)
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Text(
                              'Your turn to respond',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Brand.brand700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (status == 'open' && yourTurn && pending.isNotEmpty) ...[
                      Expanded(
                        child: FilledButton(
                          onPressed: () => _respond(n, 'accept'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                          ),
                          child: const Text('Accept'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _respond(n, 'counter'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                          ),
                          child: const Text('Counter'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _respond(n, 'decline'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            foregroundColor: Brand.danger,
                          ),
                          child: const Text('Decline'),
                        ),
                      ),
                    ] else if (status == 'open' &&
                        pending.isNotEmpty &&
                        asString(pending.first['made_by']) == 'seller')
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _withdraw(n),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                          ),
                          child: const Text('Withdraw offer'),
                        ),
                      )
                    else
                      Expanded(
                        child: Text(
                          'This offer is ${negotiationStatusLabel(status).toLowerCase()}.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Brand.muted,
                          ),
                        ),
                      ),
                    if (conversationId != null) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ChatScreen(conversationId: conversationId),
                          ),
                        ),
                        icon: const Icon(
                          Icons.mode_comment_outlined,
                          size: 20,
                          color: Brand.brand700,
                        ),
                        tooltip: 'Open chat',
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
