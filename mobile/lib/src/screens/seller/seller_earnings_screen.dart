import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../order_detail_screen.dart';
import 'seller_common.dart';

class SellerEarningsScreen extends StatefulWidget {
  const SellerEarningsScreen({super.key});

  @override
  State<SellerEarningsScreen> createState() => _SellerEarningsScreenState();
}

class _SellerEarningsScreenState extends State<SellerEarningsScreen> {
  Map<String, dynamic>? _data;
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
      final data = await context.read<ApiClient>().getJson('/seller/earnings');
      if (mounted) {
        setState(() {
          _data = data;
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
      appBar: AppBar(title: const Text('Earnings')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading earnings…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final d = _data ?? const {};
    final transactions = asMapList(d['transactions']);
    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: SellerStatTile(
                  label: 'Released balance',
                  value: money(d['released_balance']),
                  icon: Icons.account_balance_wallet_outlined,
                  hint: 'Available to withdraw',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SellerStatTile(
                  label: 'In escrow',
                  value: money(d['in_escrow']),
                  icon: Icons.lock_clock_outlined,
                  hint: 'Awaiting confirmation',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SellerSection(
            title: 'Transactions',
            child: transactions.isEmpty
                ? const Text(
                    'No completed transactions yet.',
                    style: TextStyle(fontSize: 13, color: Brand.muted),
                  )
                : Column(
                    children: [
                      for (final tx in transactions)
                        InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => OrderDetailScreen(
                                orderId: asString(tx['order_id']) ?? '',
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        asString(tx['order_number']) ?? 'Order',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Gross ${money(tx['gross'])} · Fees ${money(tx['fees'])}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Brand.muted,
                                        ),
                                      ),
                                      Text(
                                        '${(asString(tx['status']) ?? '').replaceAll('_', ' ')} · ${dateLabel(asDate(tx['created_at']))}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Brand.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      money(tx['net']),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      asDate(tx['released_at']) != null
                                          ? 'Released'
                                          : 'In escrow',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: asDate(tx['released_at']) != null
                                            ? Brand.success
                                            : Brand.muted,
                                      ),
                                    ),
                                  ],
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: Brand.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          Text(
            asString(d['note']) ?? '',
            style: const TextStyle(
              fontSize: 11,
              color: Brand.muted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
