import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'bank_accounts_screen.dart';
import 'seller_common.dart';
import '../../state/features_controller.dart';
import '../../widgets/coming_soon.dart';

class SellerWalletScreen extends StatefulWidget {
  const SellerWalletScreen({super.key});

  @override
  State<SellerWalletScreen> createState() => _SellerWalletScreenState();
}

class _SellerWalletScreenState extends State<SellerWalletScreen> {
  Map<String, dynamic>? _wallet;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (context.read<FeaturesController>().comingSoon('payouts')) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().getJson('/seller/wallet');
      if (mounted) {
        setState(() {
          _wallet = data;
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

  List<Map<String, dynamic>> get _banks => asMapList(_wallet?['bank_accounts']);
  List<Map<String, dynamic>> get _payouts => asMapList(_wallet?['payouts']);

  Future<void> _requestPayout() async {
    final available = num.tryParse(asString(_wallet?['available']) ?? '0') ?? 0;
    final minimum = num.tryParse(asString(_wallet?['min_payout']) ?? '0') ?? 0;
    if (_banks.isEmpty) {
      if (!mounted) return;
      showSnack(context, 'Add a bank account before withdrawing', error: true);
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const BankAccountsScreen()));
      _load();
      return;
    }
    final amount = TextEditingController(
      text: available >= minimum ? available.toStringAsFixed(0) : '',
    );
    String? bankId = asString(_banks.first['id']);
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Request payout'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Available: ${money(_wallet?['available'])} · Minimum: ${money(_wallet?['min_payout'])}',
                style: const TextStyle(fontSize: 12.5, color: Brand.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Amount (₦)',
                  prefixText: '₦ ',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: bankId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Pay out to'),
                items: _banks
                    .map(
                      (b) => DropdownMenuItem(
                        value: asString(b['id']),
                        child: Text(
                          '${asString(b['bank_name']) ?? 'Bank'} · ••${asString(b['account_last4']) ?? ''}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setDialogState(() => bankId = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = num.tryParse(amount.text.trim());
                if (value == null || value <= 0) return;
                Navigator.pop(context, {
                  'amount': amount.text.trim(),
                  'bank_account_id': bankId,
                });
              },
              child: const Text('Request'),
            ),
          ],
        ),
      ),
    );
    amount.dispose();
    if (result == null || !mounted) return;
    try {
      await context.read<ApiClient>().post('/seller/payouts', body: result);
      if (mounted) showSnack(context, 'Payout requested');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<FeaturesController>().comingSoon('payouts')) {
      return const ComingSoonScreen(title: 'Wallet & payouts', feature: 'payouts');
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet & payouts')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading wallet…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final w = _wallet ?? const {};
    final frozen = asBool(w['payouts_frozen']);
    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Brand.brand800, Brand.brand700],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Available to withdraw',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  money(w['available']),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _WalletChip(
                      label: 'In escrow',
                      value: money(w['in_escrow']),
                    ),
                    const SizedBox(width: 8),
                    _WalletChip(label: 'On hold', value: money(w['on_hold'])),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: frozen ? null : _requestPayout,
                        style: FilledButton.styleFrom(
                          backgroundColor: Brand.accent500,
                          foregroundColor: Brand.brand800,
                        ),
                        child: const Text('Request payout'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const BankAccountsScreen(),
                            ),
                          );
                          _load();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.transparent,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                        child: const Text('Bank accounts'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (frozen) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Brand.amber50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Brand.amber200),
              ),
              child: const Text(
                'Payouts are on hold while a buyer complaint is being reviewed. You can still receive orders.',
                style: TextStyle(
                  fontSize: 12,
                  color: Brand.amber900,
                  height: 1.4,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          SellerSection(
            title: 'Balance breakdown',
            child: Column(
              children: [
                SellerBalanceRow(
                  label: 'In escrow (unreleased)',
                  value: money(w['in_escrow']),
                ),
                SellerBalanceRow(
                  label: 'Clearing',
                  value: money(w['clearing']),
                ),
                SellerBalanceRow(label: 'On hold', value: money(w['on_hold'])),
                SellerBalanceRow(
                  label: 'Pending payouts',
                  value: money(w['pending_payouts']),
                ),
                SellerBalanceRow(
                  label: 'Already withdrawn',
                  value: money(w['withdrawn']),
                ),
                const Divider(height: 18),
                SellerBalanceRow(
                  label: 'Released total',
                  value: money(w['released_total']),
                  strong: true,
                ),
              ],
            ),
          ),
          SellerSection(
            title: 'Payout accounts',
            trailing: TextButton(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BankAccountsScreen()),
                );
                _load();
              },
              child: const Text('Manage'),
            ),
            child: _banks.isEmpty
                ? const Text(
                    'No bank account on file. Add one to withdraw your available balance.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Brand.muted,
                      height: 1.4,
                    ),
                  )
                : Column(
                    children: [
                      for (final bank in _banks)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_balance_outlined,
                                size: 18,
                                color: Brand.brand700,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${asString(bank['bank_name']) ?? 'Bank'} · ••${asString(bank['account_last4']) ?? ''}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (asBool(bank['is_default']))
                                const StatusPill(
                                  label: 'Default',
                                  tone: 'good',
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          SellerSection(
            title: 'Payout history',
            child: _payouts.isEmpty
                ? const Text(
                    'No payouts yet.',
                    style: TextStyle(fontSize: 13, color: Brand.muted),
                  )
                : Column(
                    children: [
                      for (final pay in _payouts)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Brand.line),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      money(pay['amount']),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${asString(asMap(pay['bank_account'])['bank_name']) ?? 'Bank'} · ••${asString(asMap(pay['bank_account'])['account_last4']) ?? ''}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Brand.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              StatusPill(
                                label: (asString(pay['status']) ?? 'pending')
                                    .replaceAll('_', ' '),
                                tone: payoutStatusTone(asString(pay['status'])),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          Text(
            asString(w['note']) ??
                'Withdrawals are paid to your verified bank account by our licensed payout partner.',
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

class _WalletChip extends StatelessWidget {
  const _WalletChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: Colors.white60),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
