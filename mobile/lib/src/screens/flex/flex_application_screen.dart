import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/flex.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../order_detail_screen.dart';
import 'flex_common.dart';

class FlexApplicationScreen extends StatefulWidget {
  const FlexApplicationScreen({super.key, required this.applicationId});

  final String applicationId;

  @override
  State<FlexApplicationScreen> createState() => _FlexApplicationScreenState();
}

class _FlexApplicationScreenState extends State<FlexApplicationScreen> {
  Map<String, dynamic>? _app;
  bool _loading = true;
  bool _busy = false;
  bool _terms = false;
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
        '/bnpl/applications/${widget.applicationId}',
      );
      if (mounted) {
        setState(() {
          _app = data;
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

  Future<void> _acceptTerms() async {
    if (!_terms) {
      showSnack(
        context,
        'Tick the box to accept the financing terms',
        error: true,
      );
      return;
    }
    setState(() => _busy = true);
    final api = context.read<ApiClient>();
    try {
      final pay = asMap(
        await api.post(
          '/bnpl/applications/${widget.applicationId}/accept',
          body: {'accept_terms': true},
        ),
      );
      if (!mounted) return;
      final paid = await showModalBottomSheet<bool>(
        context: context,
        isDismissible: false,
        isScrollControlled: true,
        builder: (_) => FlexPaySheet(
          authorizationUrl: asString(pay['authorization_url']),
          reference: asString(pay['payment_reference']),
          orderId: asString(_app?['order_id']),
          amount: asString(pay['down_payment']),
        ),
      );
      if (!mounted) return;
      if (paid == true) {
        final orderId = asString(_app?['order_id']);
        await _load();
        if (!mounted) return;
        showSnack(context, 'Down payment confirmed — order funded');
        if (orderId != null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) =>
                  OrderDetailScreen(orderId: orderId, justPlaced: true),
            ),
          );
          return;
        }
      }
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _payInstalment(Map<String, dynamic> instalment) async {
    setState(() => _busy = true);
    final api = context.read<ApiClient>();
    try {
      final pay = asMap(
        await api.post('/bnpl/installments/${instalment['id']}/pay'),
      );
      if (!mounted) return;
      final paid = await showModalBottomSheet<bool>(
        context: context,
        isDismissible: false,
        isScrollControlled: true,
        builder: (_) => FlexPaySheet(
          authorizationUrl: asString(pay['authorization_url']),
          reference: asString(pay['payment_reference']),
          amount: asString(pay['amount']),
          onCheck: () async {
            final data = await api.getJson(
              '/bnpl/applications/${widget.applicationId}',
            );
            final agreement = asMap(data['agreement']);
            for (final item in asMapList(agreement['installments'])) {
              if (asString(item['id']) == asString(instalment['id'])) {
                return asString(item['status']) == 'paid';
              }
            }
            return false;
          },
        ),
      );
      if (!mounted) return;
      if (paid == true) showSnack(context, 'Instalment paid');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw() async {
    if (!await showConfirm(
      context,
      title: 'Withdraw application?',
      confirmLabel: 'Withdraw',
      destructive: true,
    )) {
      return;
    }
    if (!mounted) return;
    try {
      await context.read<ApiClient>().post(
        '/bnpl/applications/${widget.applicationId}/withdraw',
      );
      if (mounted) showSnack(context, 'Application withdrawn');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Goods Flex plan')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading Goods Flex plan…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final a = _app ?? const {};
    final status = asString(a['status']) ?? '';
    final agreement = asMap(a['agreement']);
    final terms = asMap(a['offer_terms']);
    final orderId = asString(a['order_id']);
    final installmentList = agreement.isNotEmpty
        ? asMapList(agreement['installments'])
        : asMapList(terms['schedule']);

    final option = terms.isNotEmpty
        ? FlexOption.fromJson({
            ...terms,
            if (agreement.isNotEmpty) ...{
              'down_payment': agreement['down_payment'],
              'financed_amount': agreement['financed_amount'],
              'financing_charge': agreement['financing_charge'],
              'total_payable': agreement['total_payable'],
              'booking_fee': agreement['booking_fee'],
              'due_today': agreement['due_today'],
              'monthly_installment': terms['monthly_installment'],
            },
          })
        : null;

    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Brand.brand800, Brand.brand700],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.event_available_outlined,
                      color: Brand.accent400,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Goods Flex',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        flexStatusLabel(status),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  money(a['purchase_amount']),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
                Text(
                  '${asInt(a['tenor_months'])}-month plan · Application ${(asString(a['id']) ?? '').substring(0, 8)}',
                  style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                ),
                if (agreement.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Outstanding ${money(agreement['outstanding_balance'])}',
                    style: const TextStyle(
                      color: Brand.accent400,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (status == 'declined')
            Container(
              padding: const EdgeInsets.all(14),
              decoration: webCard(),
              child: Text(
                asString(a['decline_reason']) ??
                    'This application was not approved.',
                style: const TextStyle(
                  fontSize: 13,
                  color: Brand.muted,
                  height: 1.45,
                ),
              ),
            )
          else ...[
            if (option != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: webCard(),
                child: FlexBreakdown(
                  downPayment: option.downPayment,
                  bookingFee: option.bookingFee,
                  dueToday: option.dueToday,
                  financedAmount: option.financedAmount,
                  financingCharge: option.financingCharge,
                  monthly: option.monthlyInstallment,
                  totalPayable: option.totalPayable,
                  apr: option.aprDisclosure,
                ),
              ),
            if (status == 'approved') ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: webCard(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Review and accept the lender terms',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'The down payment and booking fee are due today. The financed balance is repaid monthly to the '
                      'lending partner. Your order is funded only after your down payment is confirmed.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Brand.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      value: _terms,
                      onChanged: (v) => setState(() => _terms = v ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'I have read and accept these financing terms and can afford the repayments.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : _acceptTerms,
                      child: Text(
                        'Accept & pay ${money(option?.dueToday)} today',
                      ),
                    ),
                    TextButton(
                      onPressed: _withdraw,
                      child: const Text('Withdraw application'),
                    ),
                  ],
                ),
              ),
            ],
            if (status == 'accepted' && option != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: webCard(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Complete your down payment',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Your terms are accepted. Pay the down payment and booking fee to fund the order.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Brand.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () {
                              setState(() => _terms = true);
                              _acceptTerms();
                            },
                      child: Text('Pay ${money(option.dueToday)} now'),
                    ),
                    TextButton(
                      onPressed: _withdraw,
                      child: const Text('Withdraw application'),
                    ),
                  ],
                ),
              ),
            ],
            if (['active', 'completed', 'defaulted'].contains(status) &&
                agreement.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: webCard(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Repayment schedule',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final raw in installmentList)
                      _InstalmentRow(
                        instalment: raw,
                        busy: _busy,
                        onPay: () => _payInstalment(raw),
                      ),
                  ],
                ),
              ),
            ],
            if (orderId != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => OrderDetailScreen(orderId: orderId),
                  ),
                ),
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('View order'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _InstalmentRow extends StatelessWidget {
  const _InstalmentRow({
    required this.instalment,
    required this.busy,
    required this.onPay,
  });

  final Map<String, dynamic> instalment;
  final bool busy;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final status = asString(instalment['status']) ?? 'scheduled';
    final paid = status == 'paid';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Brand.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Instalment ${asInt(instalment['sequence'])}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${dateLabel(asDate(instalment['due_date']))} · ${status.replaceAll('_', ' ')}',
                  style: const TextStyle(fontSize: 11, color: Brand.muted),
                ),
              ],
            ),
          ),
          Text(
            money(instalment['amount']),
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 8),
          if (!paid && ['scheduled', 'overdue', 'failed'].contains(status))
            FilledButton(
              onPressed: busy ? null : onPay,
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: const Text('Pay', style: TextStyle(fontSize: 12)),
            )
          else
            StatusChipFlex(status: status),
        ],
      ),
    );
  }
}

class StatusChipFlex extends StatelessWidget {
  const StatusChipFlex({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final paid = status == 'paid';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: paid ? Brand.brand50 : Brand.amber50,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: paid ? Brand.brand800 : Brand.amber900,
        ),
      ),
    );
  }
}
