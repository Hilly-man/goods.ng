import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'flex_application_screen.dart';

class FlexOptionCard extends StatelessWidget {
  const FlexOptionCard({
    super.key,
    required this.selected,
    required this.tenorMonths,
    required this.monthly,
    required this.dueToday,
    required this.onTap,
  });

  final bool selected;
  final int tenorMonths;
  final String monthly;
  final String dueToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? Brand.brand50 : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? Brand.brand600 : Brand.line,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '$tenorMonths months',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: Brand.brand600,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${money(monthly)}/month',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              '${money(dueToday)} due today',
              style: const TextStyle(fontSize: 11.5, color: Brand.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class FlexBreakdown extends StatelessWidget {
  const FlexBreakdown({
    super.key,
    required this.downPayment,
    required this.bookingFee,
    required this.dueToday,
    required this.financedAmount,
    required this.financingCharge,
    required this.monthly,
    required this.totalPayable,
    this.apr,
  });

  final String downPayment;
  final String bookingFee;
  final String dueToday;
  final String financedAmount;
  final String financingCharge;
  final String monthly;
  final String totalPayable;
  final String? apr;

  @override
  Widget build(BuildContext context) {
    final booking = num.tryParse(bookingFee) ?? 0;
    return Column(
      children: [
        _row('Down payment', money(downPayment)),
        if (booking > 0) _row('Booking fee', money(bookingFee)),
        _row('Due today', money(dueToday), strong: true),
        const Divider(height: 18),
        _row('Financed amount', money(financedAmount)),
        _row('Financing charge', money(financingCharge)),
        _row('Monthly instalment', money(monthly), strong: true),
        _row('Total loan repayable', money(totalPayable)),
        if (apr != null && apr!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              apr!,
              style: const TextStyle(
                fontSize: 10.5,
                color: Brand.muted,
                height: 1.45,
              ),
            ),
          ),
      ],
    );
  }

  Widget _row(String label, String value, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: strong ? 13.5 : 12.5,
              color: strong ? Brand.ink : Brand.muted,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: strong ? 15 : 12.5,
            fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

String flexStatusLabel(String status) => switch (status) {
  'approved' => 'Approved',
  'accepted' => 'Awaiting down payment',
  'active' => 'Active',
  'completed' => 'Completed',
  'defaulted' => 'Defaulted',
  'cancelled' => 'Cancelled',
  'declined' => 'Declined',
  _ => status.replaceAll('_', ' '),
};

String flexStatusTone(String status) => switch (status) {
  'approved' => 'info',
  'accepted' => 'warn',
  'active' => 'good',
  'completed' => 'good',
  'declined' || 'cancelled' => 'bad',
  'defaulted' => 'bad',
  _ => 'neutral',
};

void openFlexApplication(BuildContext context, String applicationId) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => FlexApplicationScreen(applicationId: applicationId),
    ),
  );
}

/// Bottom sheet that opens the lender/payment page and checks whether the payment landed.
class FlexPaySheet extends StatefulWidget {
  const FlexPaySheet({
    super.key,
    required this.authorizationUrl,
    required this.reference,
    this.orderId,
    this.onCheck,
    this.amount,
  });

  final String? authorizationUrl;
  final String? reference;
  final String? orderId;
  final Future<bool> Function()? onCheck;
  final String? amount;

  @override
  State<FlexPaySheet> createState() => _FlexPaySheetState();
}

class _FlexPaySheetState extends State<FlexPaySheet> {
  bool _checking = false;
  bool _opened = false;

  Future<void> _open() async {
    final url = AppConfig.webUrl(widget.authorizationUrl);
    if (url.isEmpty) {
      showSnack(
        context,
        'No payment link returned. Check the application page.',
        error: true,
      );
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    setState(() => _opened = true);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showSnack(context, 'Could not open the payment page', error: true);
    }
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    try {
      if (widget.onCheck != null) {
        if (await widget.onCheck!()) {
          if (mounted) Navigator.pop(context, true);
          return;
        }
      } else if (widget.orderId != null) {
        final api = context.read<ApiClient>();
        final deadline = DateTime.now().add(const Duration(seconds: 40));
        while (DateTime.now().isBefore(deadline)) {
          final data = await api.getJson('/orders/${widget.orderId}');
          final status = asString(data['status']);
          if (status != 'pending_payment' ||
              asString(data['paid_at']) != null) {
            if (mounted) Navigator.pop(context, true);
            return;
          }
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
      if (mounted) {
        showSnack(
          context,
          'Payment is still pending. Complete it in the browser, then try again.',
        );
      }
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Could not confirm payment yet. Try again in a moment.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.paddingOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.payments_outlined, size: 34, color: Brand.brand700),
          const SizedBox(height: 8),
          Text(
            widget.amount == null
                ? 'Complete payment'
                : 'Pay ${money(widget.amount)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Complete the payment in the secure checkout page, then return here to confirm. '
            'The seller is notified as soon as the money reaches escrow.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Brand.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _open,
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text(_opened ? 'Reopen payment page' : 'Open payment page'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _checking ? null : _check,
            child: _checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Brand.brand600,
                    ),
                  )
                : const Text('I have paid — check status'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Pay later'),
          ),
        ],
      ),
    );
  }
}
